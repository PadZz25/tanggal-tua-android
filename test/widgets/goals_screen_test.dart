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
import 'package:tanggaltua/features/goals/goals_screen.dart';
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
  ThemeData? theme,
  double textScale = 1.0,
  bool disableAnimations = false,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: theme ?? appLightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: const GoalsScreen(),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'empty GoalsScreen creates a goal and navigates to GoalDetailScreen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, disableAnimations: true));
      await tester.pumpAndSettle();

      expect(find.text('Belum ada target tabungan'), findsOneWidget);
      expect(find.text('0/3 aktif'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Buat target').first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Dana darurat');
      await tester.enterText(find.byType(TextField).at(1), '500rb');
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      // Navigated directly to GoalDetailScreen.
      expect(find.text('Dana darurat'), findsOneWidget);
      expect(find.text('Sisihkan'), findsOneWidget);
      expect(find.text('Tarik'), findsOneWidget);
    },
  );

  testWidgets(
    'GoalsScreen enforces 3 active limit, shows completed and toggles archived, with Semantics tap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ctx = await _setup();
      addTearDown(ctx.db.close);

      await ctx.repo.createGoal(
        name: 'Target Satu',
        targetAmount: 100000,
        deadline: '2026-12-10',
        today: '2026-11-22',
      );
      await ctx.repo.createGoal(
        name: 'Target Dua',
        targetAmount: 150000,
        deadline: '2026-12-20',
        today: '2026-11-22',
      );
      await ctx.repo.createGoal(
        name: 'Target Tiga',
        targetAmount: 200000,
        deadline: '2026-12-30',
        today: '2026-11-22',
      );
      // Insert completed & archived directly in DB so active limit stays at 3.
      await ctx.db.into(ctx.db.goals).insert(
            goalToCompanion(
              const GoalRecord(
                id: 'g-done',
                name: 'Headset Lama',
                targetAmount: 50000,
                startDate: '2026-11-01',
                deadline: '2026-11-20',
                status: GoalStatus.completed,
                lastMilestone: 100,
                createdAt: '2026-11-01T00:00:00Z',
              ),
            ),
          );
      await ctx.db.into(ctx.db.goals).insert(
            goalToCompanion(
              const GoalRecord(
                id: 'g-arch',
                name: 'Jaket Arsip',
                targetAmount: 80000,
                startDate: '2026-11-01',
                deadline: '2026-11-25',
                status: GoalStatus.archived,
                lastMilestone: 25,
                createdAt: '2026-11-01T01:00:00Z',
              ),
            ),
          );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(ctx.db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, theme: appDarkTheme, textScale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('3/3 aktif'), findsOneWidget);
      expect(find.textContaining('Batas 3 target aktif tercapai'), findsOneWidget);

      final handle = tester.ensureSemantics();
      try {
        final cardSemantics = tester.getSemantics(find.text('Target Satu'));
        expect(
          cardSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
      } finally {
        handle.dispose();
      }

      await tester.scrollUntilVisible(
        find.text('Selesai'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Selesai'), findsOneWidget);
      expect(find.text('Headset Lama'), findsOneWidget);
      expect(find.text('Jaket Arsip'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Lihat arsip (1)'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Lihat arsip (1)'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Jaket Arsip'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Jaket Arsip'), findsOneWidget);
      expect(find.text('Sembunyikan arsip'), findsOneWidget);
    },
  );
}
