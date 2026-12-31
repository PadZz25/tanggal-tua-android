import 'dart:math' as math;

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

class _AsyncSpyReminderClient implements ReminderNotificationClient {
  int inFlight = 0;
  int maxInFlight = 0;
  int cancelCalls = 0;
  int scheduleCalls = 0;
  bool failNextCancel = false;
  final List<String> events = [];
  List<ReminderScheduleSlot> scheduledSlots = const [];

  void _enter(String label) {
    inFlight += 1;
    maxInFlight = math.max(maxInFlight, inFlight);
    events.add('$label:start');
  }

  void _exit(String label) {
    events.add('$label:end');
    inFlight -= 1;
  }

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<void> cancelAllDailyReminders() async {
    cancelCalls += 1;
    _enter('cancel');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (failNextCancel) {
      failNextCancel = false;
      _exit('cancel');
      throw StateError('transient cancel failure');
    }
    scheduledSlots = const [];
    _exit('cancel');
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
    scheduleCalls += 1;
    final first = slots.first.scheduledAt;
    final tag =
        'schedule:${first.hour.toString().padLeft(2, '0')}:${first.minute.toString().padLeft(2, '0')}';
    _enter(tag);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    scheduledSlots = slots;
    _exit(tag);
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

  test('syncDailyReminderNotification never runs concurrently on same client', () async {
    final client = _AsyncSpyReminderClient();
    final now = DateTime(2026, 12, 31, 10, 0);

    await Future.wait([
      syncDailyReminderNotification(
        client: client,
        enabled: true,
        reminderTime: '19:00',
        isLoggedToday: false,
        now: now,
      ),
      syncDailyReminderNotification(
        client: client,
        enabled: true,
        reminderTime: '20:00',
        isLoggedToday: false,
        now: now,
      ),
      syncDailyReminderNotification(
        client: client,
        enabled: true,
        reminderTime: '21:00',
        isLoggedToday: false,
        now: now,
      ),
    ]);

    expect(client.maxInFlight, 1);
    expect(client.events, [
      'cancel:start',
      'cancel:end',
      'schedule:19:00:start',
      'schedule:19:00:end',
      'cancel:start',
      'cancel:end',
      'schedule:20:00:start',
      'schedule:20:00:end',
      'cancel:start',
      'cancel:end',
      'schedule:21:00:start',
      'schedule:21:00:end',
    ]);
    expect(client.scheduledSlots.first.scheduledAt.hour, 21);
  });

  test('ReminderSyncCoordinator deduplicates identical concurrent syncs and serializes distinct updates', () async {
    final client = _AsyncSpyReminderClient();
    final coordinator = ReminderSyncCoordinator(client);
    final now = DateTime(2026, 12, 31, 10, 0);

    // Identical simultaneous calls -> executed once only.
    await Future.wait([
      coordinator.sync(
        enabled: true,
        reminderTime: '20:00',
        isLoggedToday: false,
        now: now,
      ),
      coordinator.sync(
        enabled: true,
        reminderTime: '20:00',
        isLoggedToday: false,
        now: now,
      ),
    ]);
    expect(client.cancelCalls, 1);
    expect(client.scheduleCalls, 1);
    expect(client.maxInFlight, 1);

    // Distinct rapid time changes -> serialized, final state is 21:00.
    await Future.wait([
      coordinator.sync(
        enabled: true,
        reminderTime: '18:00',
        isLoggedToday: false,
        now: now,
      ),
      coordinator.sync(
        enabled: true,
        reminderTime: '19:30',
        isLoggedToday: false,
        now: now,
      ),
      coordinator.sync(
        enabled: true,
        reminderTime: '21:00',
        isLoggedToday: false,
        now: now,
      ),
    ]);
    expect(client.maxInFlight, 1);
    expect(client.scheduledSlots.first.scheduledAt.hour, 21);
    expect(client.scheduledSlots.first.scheduledAt.minute, 0);
  });

  test('error in one sync does not block subsequent syncs', () async {
    final client = _AsyncSpyReminderClient()..failNextCancel = true;
    final coordinator = ReminderSyncCoordinator(client);
    final now = DateTime(2026, 12, 31, 10, 0);

    await expectLater(
      coordinator.sync(
        enabled: true,
        reminderTime: '20:00',
        isLoggedToday: false,
        now: now,
      ),
      throwsA(isA<StateError>()),
    );

    await coordinator.sync(
      enabled: true,
      reminderTime: '20:00',
      isLoggedToday: false,
      now: now,
    );
    expect(client.maxInFlight, 1);
    expect(client.scheduledSlots.length, 7);
    expect(client.scheduledSlots.first.scheduledAt.hour, 20);
  });
}
