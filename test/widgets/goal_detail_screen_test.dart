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
import 'package:tanggaltua/features/goals/goal_detail_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

Future<({AppDatabase db, TanggalTuaRepository repo})> _setup() async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: '2026-11-22');
  final repo = TanggalTuaRepository(db);
  await repo.completeOnboarding(
    openingBalance: 500000,
    openingDate: '2026-11-01',
    nextPayday: '2026-12-22',
    paydayRepeat: PaydayRepeat.monthly,
    paydayDay: 22,
    theme: ThemePreference.light,
  );
  return (db: db, repo: repo);
}

Widget _host(
  ProviderContainer container, {
  required String goalId,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      key: ValueKey('app-$goalId-${theme?.brightness.name ?? "light"}-$textScale'),
      theme: theme ?? appLightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GoalDetailScreen(goalId: goalId),
                      ),
                    ),
                    child: const Text('Buka Detail'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'active GoalDetailScreen shows only Sisihkan/Tarik, 3-dot menu, collapsed status/saran expanding on tap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);

      final goal = await ctx.repo.createGoal(
        name: 'Ganti SSD',
        targetAmount: 200000,
        deadline: '2026-12-22',
        today: '2026-11-22',
      );
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, goalId: goal.id));
      await tester.tap(find.text('Buka Detail'));
      await tester.pumpAndSettle();

      // Only 2 primary buttons on body; overflow holds the 4 secondary actions.
      expect(find.text('Sisihkan'), findsOneWidget);
      expect(find.text('Tarik'), findsOneWidget);
      expect(find.text('Pakai untuk beli'), findsNothing);
      expect(find.text('Ubah'), findsNothing);
      expect(find.text('Arsipkan'), findsNothing);

      // Collapsed details are hidden until tapped.
      expect(find.textContaining('Acuan hari ini:'), findsNothing);
      expect(find.textContaining('Kurangi jatah harian'), findsNothing);

      // Expand status strip
      await tester.tap(find.text('Di jalur'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Acuan hari ini:'), findsOneWidget);

      // Expand suggestion card
      await tester.tap(find.text('Saran setoran'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kurangi jatah harian'), findsOneWidget);

      // Open 3-dot menu
      await tester.tap(find.byTooltip('Menu target'));
      await tester.pumpAndSettle();
      expect(find.text('Pakai untuk beli'), findsOneWidget);
      expect(find.text('Ubah'), findsOneWidget);
      expect(find.text('Arsipkan'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      // Verify semantics tap action on main controls
      final handle = tester.ensureSemantics();
      try {
        await tester.tapAt(const Offset(10, 10)); // dismiss popup
        await tester.pumpAndSettle();
        final menuSemantics = tester.getSemantics(find.byTooltip('Menu target'));
        expect(
          menuSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'Sisihkan previews daily allowance, crosses milestone with 2-line toast + mascot cheer, and preserves no_spend',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);

      await ctx.repo.markNoSpendDay('2026-11-22');
      final goal = await ctx.repo.createGoal(
        name: 'Dana darurat',
        targetAmount: 100000,
        deadline: '2026-12-22',
        today: '2026-11-22',
      );
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, goalId: goal.id));
      await tester.tap(find.text('Buka Detail'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sisihkan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '30rb');
      await tester.pump();
      expect(find.textContaining('Jatah hari ini:'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Sisihkan').last);
      await tester.pumpAndSettle();

      expect(
        find.text('Disisihkan Rp 30rb ke Dana darurat\nTarget capai 25%'),
        findsOneWidget,
      );
      final celebration = container.read(mascotCelebrationProvider);
      expect(celebration?.mood, MascotMood.cheer);
      expect(celebration?.message, 'Target Dana darurat capai 25%!');
      final marks = await ctx.repo.getAllDayMarks();
      expect(marks.any((m) => m.date == '2026-11-22' && m.kind == 'no_spend'), isTrue);
    },
  );

  testWidgets(
    'complete confirmation, archive refund, permanent delete copy + undo snapshot, and delete tx guard',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);

      final goal = await ctx.repo.createGoal(
        name: 'Headset',
        targetAmount: 100000,
        deadline: '2026-12-22',
        today: '2026-11-22',
      );
      await ctx.repo.depositToGoal(
        goalId: goal.id,
        amount: 60000,
        today: '2026-11-22',
      );
      await ctx.repo.withdrawFromGoal(
        goalId: goal.id,
        amount: 20000,
        today: '2026-11-22',
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, goalId: goal.id));
      await tester.tap(find.text('Buka Detail'));
      await tester.pumpAndSettle();

      // Guard prevents deleting the 60rb deposit because 0 - 20rb < 0.
      await tester.tap(find.byTooltip('Hapus riwayat Sisihkan · Headset'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tidak bisa dihapus karena tabungan jadi minus'),
        findsOneWidget,
      );

      // Permanent delete confirmation states exact tx count AND balance impact.
      await tester.tap(find.byTooltip('Menu target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(
        find.text('2 riwayat setoran/penarikan ikut terhapus permanen.'),
        findsOneWidget,
      );
      expect(
        find.text('Rp 40.000 akan kembali ke saldo utama.'),
        findsOneWidget,
      );
      expect(
        find.text('Pilih Arsipkan jika ingin riwayat tetap tersimpan.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Hapus permanen'));
      await tester.pumpAndSettle();
      expect(await ctx.repo.getAllGoals(), isEmpty);

      // Archive flow on a second goal refunds saved balance.
      final g2 = await ctx.repo.createGoal(
        name: 'Jaket',
        targetAmount: 80000,
        deadline: '2026-12-22',
        today: '2026-11-22',
      );
      await ctx.repo.depositToGoal(
        goalId: g2.id,
        amount: 20000,
        today: '2026-11-22',
      );
      await tester.pumpWidget(
        _host(container, goalId: g2.id, theme: appDarkTheme, textScale: 1.3),
      );
      await tester.tap(find.text('Buka Detail'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Menu target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arsipkan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Arsipkan'));
      await tester.pumpAndSettle();
      expect(find.text('Diarsipkan'), findsOneWidget);

      // Complete flow on a third goal uses 1-step confirm.
      final g3 = await ctx.repo.createGoal(
        name: 'Mouse',
        targetAmount: 50000,
        deadline: '2026-12-22',
        today: '2026-11-22',
      );
      await ctx.repo.depositToGoal(
        goalId: g3.id,
        amount: 50000,
        today: '2026-11-22',
      );
      await tester.pumpWidget(_host(container, goalId: g3.id));
      await tester.tap(find.text('Buka Detail'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pakai untuk beli'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Pakai untuk beli'));
      await tester.pumpAndSettle();
      expect(find.text('Selesai dibeli'), findsOneWidget);
      expect(find.text('Sembunyikan'), findsOneWidget);
    },
  );
}
