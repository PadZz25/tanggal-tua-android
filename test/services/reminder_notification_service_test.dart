import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/reminder.dart';
import 'package:tanggaltua/services/reminder_notification_service.dart';

class _FakeReminderClient implements ReminderNotificationClient {
  int cancelCalls = 0;
  List<ReminderScheduleSlot> scheduledSlots = const [];
  String? lastPayload;
  String? lastTitle;
  String? lastBody;

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<void> cancelAllDailyReminders() async {
    cancelCalls += 1;
    scheduledSlots = const [];
  }

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  }) async {
    scheduledSlots = slots;
    lastTitle = title;
    lastBody = body;
    lastPayload = payload;
  }
}

void main() {
  test('syncDailyReminderNotification cancels all when disabled', () async {
    final client = _FakeReminderClient();
    await syncDailyReminderNotification(
      client: client,
      enabled: false,
      reminderTime: '20:00',
      isLoggedToday: false,
      now: DateTime(2026, 12, 31, 10, 0),
    );
    expect(client.cancelCalls, 1);
    expect(client.scheduledSlots, isEmpty);
  });

  test('syncDailyReminderNotification schedules 7 weekly when unlogged, 6+4 when logged, and restores today on undo', () async {
    final client = _FakeReminderClient();
    final now = DateTime(2026, 12, 31, 10, 0); // Thursday

    // Unlogged before 20:00 -> includes today (1004)
    await syncDailyReminderNotification(
      client: client,
      enabled: true,
      reminderTime: '20:00',
      isLoggedToday: false,
      now: now,
    );
    expect(client.scheduledSlots.length, 7);
    expect(client.scheduledSlots.any((s) => s.id == 1004), isTrue);
    expect(client.lastPayload, dailyReminderPayload);

    // User logs tx -> cancels today (1004), keeps 6 weekly + 4 one-shot backups
    await syncDailyReminderNotification(
      client: client,
      enabled: true,
      reminderTime: '20:00',
      isLoggedToday: true,
      now: now,
    );
    expect(client.cancelCalls, 2);
    expect(client.scheduledSlots.length, 10);
    expect(client.scheduledSlots.any((s) => s.id == 1004), isFalse);
    expect(
      client.scheduledSlots.firstWhere((s) => s.id == 1011).scheduledAt,
      DateTime(2027, 1, 7, 20, 0),
    );

    // User undoes last tx -> restores today (1004)
    await syncDailyReminderNotification(
      client: client,
      enabled: true,
      reminderTime: '20:00',
      isLoggedToday: false,
      now: now,
    );
    expect(client.scheduledSlots.length, 7);
    expect(
      client.scheduledSlots.firstWhere((s) => s.id == 1004).scheduledAt,
      DateTime(2026, 12, 31, 20, 0),
    );
  });
}
