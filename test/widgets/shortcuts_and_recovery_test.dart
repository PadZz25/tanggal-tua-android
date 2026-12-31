import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/reminder.dart';
import 'package:tanggaltua/features/recovery/load_failure_screen.dart';
import 'package:tanggaltua/services/android_platform_service.dart';
import 'package:tanggaltua/services/backup_export_service.dart';
import 'package:tanggaltua/services/reminder_notification_service.dart';
import 'package:tanggaltua/theme/app_theme.dart';

class _ShortcutPlatform extends NoopAndroidPlatformService {
  _ShortcutPlatform({this.initialAction});

  final String? initialAction;
  void Function(String action)? onShortcut;

  @override
  Future<String?> getInitialShortcutAction() async => initialAction;

  @override
  void setOnShortcutAction(void Function(String action)? handler) {
    onShortcut = handler;
  }
}

class _TapNotificationClient implements ReminderNotificationClient {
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

void main() {
  testWidgets(
    'cold summary shortcut opens Ringkasan, warm quick_add shortcut and notification tap open Beranda and request focus',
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

      final platform = _ShortcutPlatform(initialAction: 'summary');
      final notifClient = _TapNotificationClient();
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          androidPlatformServiceProvider.overrideWithValue(platform),
          reminderNotificationClientProvider.overrideWithValue(notifClient),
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

      // Cold launch shortcut opened Ringkasan (tab 2).
      expect(container.read(activeTabProvider), 2);

      // Warm shortcut quick_add switches to Beranda and bumps focus tick.
      final tickBefore = container.read(quickAddFocusTickProvider);
      platform.onShortcut?.call('quick_add');
      await tester.pumpAndSettle();
      expect(container.read(activeTabProvider), 0);
      expect(container.read(quickAddFocusTickProvider), tickBefore + 1);

      // Notification tap switches back to Beranda and bumps focus tick.
      container.read(activeTabProvider.notifier).setTab(1);
      await tester.pumpAndSettle();
      notifClient.onTap?.call(dailyReminderPayload);
      await tester.pumpAndSettle();
      expect(container.read(activeTabProvider), 0);
      expect(container.read(quickAddFocusTickProvider), tickBefore + 2);
    },
  );

  testWidgets('LoadFailureScreen shows mascot, triggers emergency backup, and retries', (
    tester,
  ) async {
    var retried = false;
    var exported = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: appLightTheme,
          home: LoadFailureScreen(
            onRetry: () => retried = true,
            emergencyExporter: () async {
              exported = true;
              return BackupExportOutcome.shared;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat data'), findsOneWidget);
    await tester.tap(find.text('Ekspor cadangan'));
    await tester.pumpAndSettle();
    expect(exported, isTrue);
    expect(find.text('Cadangan darurat berhasil dibagikan.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(retried, isTrue);
  });
}
