import 'dart:ui' show Tristate;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/semantics.dart';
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

  testWidgets(
    'Pengingat card keeps header, Switch, and Jam pengingat as separate Semantics nodes',
    (tester) async {
      final handle = tester.ensureSemantics();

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

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          reminderNotificationClientProvider.overrideWithValue(
            _SpyNotificationClient(),
          ),
          androidPlatformServiceProvider.overrideWithValue(
            _SpyPlatformService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: appLightTheme,
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byKey(
          const ValueKey('reminder_enabled_switch'),
        );
        await tester.scrollUntilVisible(
          switchFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final switchNode = tester.getSemantics(switchFinder);
        final switchData = switchNode.getSemanticsData();
        expect(switchData.flagsCollection.isToggled, isNot(Tristate.none));
        expect(switchData.hasAction(SemanticsAction.tap), isTrue);
        expect(switchData.label, contains('Pengingat harian'));
        expect(switchData.label, isNot(contains('Ingatkan catat harian')));
        expect(switchData.label, isNot(contains('Jam pengingat')));

        final timeNode = tester.getSemantics(
          find.bySemanticsLabel(RegExp(r'^Jam pengingat')),
        );
        final timeData = timeNode.getSemanticsData();
        expect(timeData.flagsCollection.isButton, isTrue);
        expect(timeData.hasAction(SemanticsAction.tap), isTrue);

        SemanticsNode? ancestor = timeNode.parent;
        while (ancestor != null) {
          expect(ancestor.id, isNot(switchNode.id));
          ancestor = ancestor.parent;
        }

        final headerNode = tester.getSemantics(find.text('Pengingat'));
        expect(headerNode.id, isNot(switchNode.id));
        expect(
          headerNode.getSemanticsData().label,
          isNot(contains('Pengingat harian')),
        );
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'Pengingat caption hides when off and switches hari ini vs besok accurately',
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

      final client = _SpyNotificationClient()..grantPermission = true;
      var fakeNow = DateTime(2026, 12, 31, 10, 0);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => fakeNow),
          todayProvider.overrideWith(() => _FixedToday20261231()),
          reminderNotificationClientProvider.overrideWithValue(client),
          androidPlatformServiceProvider.overrideWithValue(
            _SpyPlatformService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appLightTheme,
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder = find.byKey(
        const ValueKey('reminder_enabled_switch'),
      );
      await tester.scrollUntilVisible(
        switchFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Hidden when reminder is OFF.
      expect(find.textContaining('Berikutnya:'), findsNothing);

      // Enable -> unlogged before 20:00 -> hari ini.
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(find.text('Berikutnya: hari ini sekitar 20:00'), findsOneWidget);

      // Log an expense today -> switches to besok.
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 10000,
        categoryId: 'cat-makan',
        note: 'Makan siang',
        date: '2026-12-31',
        source: TransactionSource.quick,
      );
      await tester.pumpAndSettle();
      expect(find.text('Berikutnya: besok sekitar 20:00'), findsOneWidget);

      // Delete tx, move clock past 20:00 -> still besok.
      final txs = await repo.getAllTransactions();
      await repo.deleteTransaction(txs.first.id);
      fakeNow = DateTime(2026, 12, 31, 20, 30);
      container.read(currentMinutesProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Berikutnya: besok sekitar 20:00'), findsOneWidget);
    },
  );
}

class _FixedToday20261231 extends TodayNotifier {
  @override
  String build() => '2026-12-31';
}
