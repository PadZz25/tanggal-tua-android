import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/reminder.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';
import 'package:tanggaltua/services/android_platform_service.dart';
import 'package:tanggaltua/services/reminder_notification_service.dart';
import 'package:tanggaltua/theme/app_theme.dart';

class _ShortcutSpy extends NoopAndroidPlatformService {
  void Function(String action)? onShortcut;

  @override
  void setOnShortcutAction(void Function(String action)? handler) {
    onShortcut = handler;
  }
}

class _NotificationSpy implements ReminderNotificationClient {
  void Function(String? payload)? onTap;

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<void> cancelAllDailyReminders() async {}

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {
    onTap = onNotificationTap;
  }

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  }) async {}
}

class _FixedTodayPastPayday extends TodayNotifier {
  @override
  String build() => '2026-12-05';
}

void main() {
  testWidgets('bottom NavigationBar matches web bar styling and clock icon', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    await ensureSeeded(db, currentToday: '2026-11-22');
    await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
        .write(
          const SettingsEntriesCompanion(
            hasOnboarded: Value(true),
            openingBalance: Value(800000),
            openingDate: Value('2026-11-01'),
            nextPayday: Value('2026-12-01'),
            paydayRepeat: Value('monthly'),
            paydayDay: Value(1),
            theme: Value('light'),
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.destinations.length, 3);
    expect(navBar.height, isNull);

    final theme = appLightTheme.navigationBarTheme;
    expect(theme.height, 64);
    expect(theme.indicatorShape, isA<StadiumBorder>());

    final selectedLabel = theme.labelTextStyle!.resolve({WidgetState.selected});
    final idleLabel = theme.labelTextStyle!.resolve({});
    expect(selectedLabel?.fontSize, 11);
    expect(selectedLabel?.fontWeight, FontWeight.w800);
    expect(idleLabel?.fontSize, 11);
    expect(idleLabel?.fontWeight, FontWeight.w700);
    expect(theme.iconTheme!.resolve({})?.size, 19);

    final riwayatDest = navBar.destinations[1] as NavigationDestination;
    expect(riwayatDest.label, 'Riwayat');
    expect((riwayatDest.icon as Icon).icon, Icons.schedule_outlined);
    expect((riwayatDest.selectedIcon as Icon).icon, Icons.schedule_rounded);

    final ringkasanDest = navBar.destinations[2] as NavigationDestination;
    expect(ringkasanDest.label, 'Ringkasan');
    expect((ringkasanDest.icon as Icon).icon, Icons.pie_chart_outline_rounded);
    expect((ringkasanDest.selectedIcon as Icon).icon, Icons.pie_chart_rounded);

    final borderWrapper = tester.widget<Container>(
      find.ancestor(
        of: find.byType(NavigationBar),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = borderWrapper.decoration as BoxDecoration;
    expect(
      (decoration.border as Border).top,
      BorderSide(color: AppColors.light.border),
    );

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('Pengaturan'), findsNothing);

    // Gear icon in Beranda header pushes SettingsScreen with a back button.
    final gear = find.byTooltip('Pengaturan');
    expect(gear, findsOneWidget);
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.byTooltip('Kembali'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsOneWidget);
  });

  testWidgets(
    'paydayNeeded CTA opens Jadwal kiriman directly and returns straight to Beranda',
    (tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      await ensureSeeded(db, currentToday: '2026-12-05');
      await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
          .write(
            const SettingsEntriesCompanion(
              hasOnboarded: Value(true),
              openingBalance: Value(800000),
              openingDate: Value('2026-11-01'),
              nextPayday: Value('2026-12-01'),
              paydayRepeat: Value('none'),
              theme: Value('light'),
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedTodayPastPayday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(UiStrings.setNextPaydayCta));
      await tester.pumpAndSettle();
      expect(find.byType(PaydaySettingsPage), findsOneWidget);
      expect(find.text('Jadwal kiriman'), findsOneWidget);

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(PaydaySettingsPage), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Beranda'), findsOneWidget);
    },
  );

  testWidgets(
    'shortcuts and notification tap pop Settings detail pages back to target tab',
    (tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      final today = todayDate();
      final nextMonth = addDays(today, 20);
      await ensureSeeded(db, currentToday: today);
      await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
          .write(
            SettingsEntriesCompanion(
              hasOnboarded: const Value(true),
              openingBalance: const Value(800000),
              openingDate: Value(today),
              nextPayday: Value(nextMonth),
              paydayRepeat: const Value('none'),
              theme: const Value('light'),
            ),
          );

      final shortcutSpy = _ShortcutSpy();
      final notificationSpy = _NotificationSpy();
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          androidPlatformServiceProvider.overrideWithValue(shortcutSpy),
          reminderNotificationClientProvider.overrideWithValue(notificationSpy),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> openDataDetail() async {
        await tester.tap(find.byTooltip('Pengaturan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cadangan & data'));
        await tester.pumpAndSettle();
        expect(find.byType(DataBackupSettingsPage), findsOneWidget);
      }

      // 1. Shortcut summary from inside Cadangan & data detail page.
      await openDataDetail();
      shortcutSpy.onShortcut?.call('summary');
      await tester.pumpAndSettle();
      expect(find.byType(DataBackupSettingsPage), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(container.read(activeTabProvider), 2);

      // 2. Shortcut quick_add from inside Cadangan & data detail page.
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      final tickBefore = container.read(quickAddFocusTickProvider);
      await openDataDetail();
      shortcutSpy.onShortcut?.call('quick_add');
      await tester.pumpAndSettle();
      expect(find.byType(DataBackupSettingsPage), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(container.read(activeTabProvider), 0);
      expect(container.read(quickAddFocusTickProvider), tickBefore + 1);

      // 3. Notification tap from inside Cadangan & data detail page.
      await openDataDetail();
      notificationSpy.onTap?.call(dailyReminderPayload);
      await tester.pumpAndSettle();
      expect(find.byType(DataBackupSettingsPage), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(container.read(activeTabProvider), 0);
      expect(container.read(quickAddFocusTickProvider), tickBefore + 2);
    },
  );
}
