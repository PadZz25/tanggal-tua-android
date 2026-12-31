import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/home/home_screen.dart';
import 'package:tanggaltua/services/android_platform_service.dart';
import 'package:tanggaltua/services/backup_export_service.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-12-31';
}

class _FixedMinutes extends CurrentMinutesNotifier {
  @override
  int build() => 21 * 60; // 21:00
}

Future<({AppDatabase db, TanggalTuaRepository repo})> _setup() async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: '2026-12-31');
  final repo = TanggalTuaRepository(db);
  await repo.completeOnboarding(
    openingBalance: 600000,
    openingDate: '2026-11-01',
    nextPayday: '2027-01-15',
    paydayRepeat: PaydayRepeat.monthly,
    paydayDay: 15,
    theme: ThemePreference.light,
  );
  // Seed 10 transactions on previous days (>30d since lastExportAt null).
  for (var i = 0; i < 10; i++) {
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 10000,
      categoryId: 'cat-makan',
      note: 'Makan $i',
      date: '2026-12-20',
      source: TransactionSource.quick,
    );
  }
  await repo.upsertBudget(
    categoryId: 'cat-makan',
    period: BudgetPeriod.month,
    amount: 90000, // spent 100k -> lewat Rp 10rb
  );
  await repo.updateSettings(
    const SettingsEntriesCompanion(
      reminderEnabled: Value(true),
      reminderTime: Value('20:00'),
    ),
  );
  return (db: db, repo: repo);
}

void main() {
  testWidgets(
    'Beranda enforces single-banner priority payday > reminder > budget > backup and actions',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);

      var nextShareStatus = ShareResultStatus.dismissed;
      var shareCalls = 0;
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
          currentMinutesProvider.overrideWith(_FixedMinutes.new),
          androidPlatformServiceProvider.overrideWithValue(
            NoopAndroidPlatformService(),
          ),
          shareFilesProvider.overrideWithValue((_) async {
            shareCalls++;
            return ShareResult('', nextShareStatus);
          }),
          jsonBackupExporterProvider.overrideWithValue(
            ({
              required db,
              required repo,
              required today,
              required shareFiles,
              nowIso,
              tempDir,
            }) async {
              final res = await shareFiles(ShareParams(text: 'mock backup'));
              if (res.status == ShareResultStatus.success) {
                await repo.updateSettings(
                  const SettingsEntriesCompanion(
                    lastExportAt: Value('2026-12-31T21:00:00Z'),
                    backupSnoozeUntil: Value(null),
                  ),
                );
                return BackupExportOutcome.shared;
              }
              return BackupExportOutcome.dismissed;
            },
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appLightTheme,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    HomeScreen(),
                    AppToastOverlay(bottomOffset: 84),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Payday beats reminder, budget, and backup.
      container.read(paydayRolledBannerProvider.notifier).show();
      await tester.pumpAndSettle();
      expect(find.text('Kiriman sudah masuk? Catat'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_reminder_banner')), findsNothing);
      expect(find.textContaining('Makan lewat'), findsNothing);
      expect(find.byKey(const ValueKey('home_backup_banner')), findsNothing);

      // 2. Dismiss payday -> reminder beats budget and backup.
      container.read(paydayRolledBannerProvider.notifier).dismiss();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_reminder_banner')), findsOneWidget);
      expect(find.text('Belum catat hari ini?'), findsOneWidget);
      expect(find.textContaining('Makan lewat'), findsNothing);
      expect(find.byKey(const ValueKey('home_backup_banner')), findsNothing);

      // Tapping Catat focuses QuickAddBar.
      final beforeTick = container.read(quickAddFocusTickProvider);
      await tester.tap(find.widgetWithText(FilledButton, 'Catat'));
      await tester.pumpAndSettle();
      expect(container.read(quickAddFocusTickProvider), beforeTick + 1);

      // 3. Dismiss reminder -> budget beats backup.
      await tester.tap(find.byTooltip('Tutup pengingat hari ini'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_reminder_banner')), findsNothing);
      expect(find.textContaining('Makan lewat'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_backup_banner')), findsNothing);

      // 4. Delete budget -> backup banner shows!
      await ctx.repo.deleteBudget('cat-makan');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_backup_banner')), findsOneWidget);

      // Dismissed share sheet does NOT update lastExportAt or hide banner.
      await tester.tap(find.widgetWithText(FilledButton, 'Ekspor'));
      await tester.pumpAndSettle();
      expect(shareCalls, 1);
      expect(container.read(toastProvider)?.message, 'Ekspor dibatalkan');
      expect((await ctx.repo.getSettings()).lastExportAt, isNull);
      expect(find.byKey(const ValueKey('home_backup_banner')), findsOneWidget);

      // Successful share updates lastExportAt and hides banner.
      nextShareStatus = ShareResultStatus.success;
      await tester.tap(find.widgetWithText(FilledButton, 'Ekspor'));
      await tester.pumpAndSettle();
      expect(shareCalls, 2);
      expect(
        container.read(toastProvider)?.message,
        'Cadangan JSON berhasil dibagikan',
      );
      expect((await ctx.repo.getSettings()).lastExportAt, isNotNull);
      expect(find.byKey(const ValueKey('home_backup_banner')), findsNothing);
    },
  );
}
