import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/reminder.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';
import 'package:tanggaltua/services/android_platform_service.dart';
import 'package:tanggaltua/services/reminder_notification_service.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';

class _SpyNotificationClient implements ReminderNotificationClient {
  bool grantPermission = false;
  int requestCalls = 0;
  int cancelCalls = 0;
  List<ReminderScheduleSlot> scheduledSlots = const [];

  @override
  Future<bool> areNotificationsEnabled() async => grantPermission;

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
  Future<bool> requestPermission() async {
    requestCalls += 1;
    return grantPermission;
  }

  @override
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  }) async {
    scheduledSlots = slots;
  }
}

class _SpyPlatformService extends NoopAndroidPlatformService {
  int openSettingsCalls = 0;

  @override
  Future<void> openNotificationSettings() async {
    openSettingsCalls += 1;
  }
}

void main() {
  testWidgets(
    'Pengingat section requests permission on ON, handles denial gracefully, enables when granted, and disables cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await ensureSeeded(db, currentToday: '2026-12-31');
      final repo = TanggalTuaRepository(db);
      await repo.completeOnboarding(
        openingBalance: 500000,
        openingDate: '2026-12-01',
        nextPayday: '2027-01-15',
        paydayRepeat: PaydayRepeat.monthly,
        paydayDay: 15,
        theme: ThemePreference.light,
      );

      final client = _SpyNotificationClient();
      final platform = _SpyPlatformService();
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          reminderNotificationClientProvider.overrideWithValue(client),
          androidPlatformServiceProvider.overrideWithValue(platform),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appLightTheme,
            home: const Scaffold(
              body: Stack(
                children: [
                  SettingsScreen(),
                  AppToastOverlay(bottomOffset: 14),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to Pengingat section; permission NOT requested at startup.
      final switchFinder = find.byKey(const ValueKey('reminder_enabled_switch'));
      await tester.scrollUntilVisible(
        switchFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(client.requestCalls, 0);

      // Toggle ON while denied -> stays OFF and shows inline warning + Buka pengaturan.
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(client.requestCalls, 1);
      expect((await repo.getSettings()).reminderEnabled, isFalse);
      expect(
        find.text('Izin notifikasi belum aktif. Aktifkan di Pengaturan HP.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Buka pengaturan'));
      await tester.tap(find.text('Buka pengaturan'));
      await tester.pumpAndSettle();
      expect(platform.openSettingsCalls, 1);

      // Toggle ON while granted -> enables & schedules slots.
      client.grantPermission = true;
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect((await repo.getSettings()).reminderEnabled, isTrue);
      expect(client.scheduledSlots, isNotEmpty);
      expect(
        find.text('Izin notifikasi belum aktif. Aktifkan di Pengaturan HP.'),
        findsNothing,
      );

      // Toggle OFF -> cancels all daily reminders.
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect((await repo.getSettings()).reminderEnabled, isFalse);
      expect(client.scheduledSlots, isEmpty);
    },
  );
}
