import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/budgets/budgets_screen.dart';
import 'package:tanggaltua/features/goals/goal_detail_screen.dart';
import 'package:tanggaltua/features/goals/goals_screen.dart';
import 'package:tanggaltua/features/summary/summary_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

Future<AppDatabase> _createDb({
  String openingDate = '2026-11-01',
  bool withData = false,
}) async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: '2026-11-22');
  await (db.update(db.settingsEntries)..where((t) => t.id.equals('main'))).write(
    SettingsEntriesCompanion(
      hasOnboarded: const Value(true),
      openingBalance: const Value(800000),
      openingDate: Value(openingDate),
      nextPayday: const Value('2026-12-01'),
      paydayRepeat: const Value('monthly'),
      paydayDay: const Value(1),
      theme: const Value('light'),
    ),
  );
  if (withData) {
    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'goal-1',
            name: 'Laptop',
            targetAmount: 5000000,
            startDate: '2026-11-01',
            deadline: '2027-06-01',
            status: 'active',
            createdAt: '2026-11-01T00:00:00Z',
          ),
        );
    final rows = [
      TransactionsCompanion.insert(
        id: 'p-1',
        type: 'expense',
        amount: 80000,
        categoryId: const Value('cat-makan'),
        note: 'Makan minggu lalu',
        date: '2026-11-10',
        occurredAt: '2026-11-10T12:00:00',
        source: 'quick',
        createdAt: '2026-11-10T12:00:00',
        updatedAt: '2026-11-10T12:00:00',
      ),
      TransactionsCompanion.insert(
        id: 'c-1',
        type: 'expense',
        amount: 100000,
        categoryId: const Value('cat-makan'),
        note: 'Makan Senin',
        date: '2026-11-16',
        occurredAt: '2026-11-16T12:00:00',
        source: 'quick',
        createdAt: '2026-11-16T12:00:00',
        updatedAt: '2026-11-16T12:00:00',
      ),
      TransactionsCompanion.insert(
        id: 'c-2',
        type: 'expense',
        amount: 25000,
        categoryId: const Value('cat-jajan'),
        note: 'Kopi Rabu',
        date: '2026-11-18',
        occurredAt: '2026-11-18T14:00:00',
        source: 'quick',
        createdAt: '2026-11-18T14:00:00',
        updatedAt: '2026-11-18T14:00:00',
      ),
      // Active savings -> Ditabung, NOT Total keluar
      TransactionsCompanion.insert(
        id: 'c-sav-active',
        type: 'expense',
        amount: 50000,
        categoryId: const Value('cat-tabungan'),
        goalId: const Value('goal-1'),
        note: 'Setor laptop',
        date: '2026-11-20',
        occurredAt: '2026-11-20T09:00:00',
        source: 'form',
        createdAt: '2026-11-20T09:00:00',
        updatedAt: '2026-11-20T09:00:00',
      ),
      // Orphan savings -> counted in Total keluar per Decision 2
      TransactionsCompanion.insert(
        id: 'c-sav-orphan',
        type: 'expense',
        amount: 15000,
        categoryId: const Value('cat-transport'),
        goalId: const Value('goal-missing'),
        note: 'Eks tabungan',
        date: '2026-11-22',
        occurredAt: '2026-11-22T09:00:00',
        source: 'form',
        createdAt: '2026-11-22T09:00:00',
        updatedAt: '2026-11-22T09:00:00',
      ),
    ];
    await db.batch((b) => b.insertAll(db.transactions, rows));
  }
  return db;
}

Widget _host(
  ProviderContainer container, {
  bool disableAnimations = false,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: appLightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
        ),
        child: const Scaffold(body: SummaryScreen()),
      ),
    ),
  );
}

void main() {
  testWidgets('empty SummaryScreen shows mascot copy and disables out-of-range nav', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = await _createDb(openingDate: '2026-11-16', withData: false);
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container));
    await tester.pumpAndSettle();

    expect(find.text(UiStrings.emptySummary), findsOneWidget);
    expect(find.text('16\u201322 Nov'), findsOneWidget);

    final prevBtn = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left_rounded),
    );
    final nextBtn = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
    );
    expect(prevBtn.onPressed, isNull);
    expect(nextBtn.onPressed, isNull);

    // Budget and Goal summary cards still render even when summary period is empty
    expect(find.byKey(const ValueKey('summary_budgets_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('summary_goals_card')), findsOneWidget);
    expect(find.text('Atur target'), findsOneWidget);
    expect(find.text('Atur anggaran'), findsOneWidget);
    await tester.tap(find.text('Atur anggaran'));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetsScreen), findsOneWidget);
  });

  testWidgets('SummaryScreen goal card shows primary active goal, opens GoalsScreen and GoalDetailScreen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = await _createDb(withData: true);
    addTearDown(db.close);
    final repo = TanggalTuaRepository(db);
    await repo.createGoal(
      name: 'Dana darurat',
      targetAmount: 500000,
      deadline: '2026-12-10',
      today: '2026-11-22',
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, disableAnimations: true));
    await tester.pumpAndSettle();

    final cardFinder = find.byKey(const ValueKey('summary_goals_card'));
    await tester.scrollUntilVisible(
      cardFinder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Kelola'), findsOneWidget);
    expect(find.text('Dana darurat'), findsOneWidget);
    expect(find.text('+1 target aktif lain'), findsOneWidget);

    await tester.tap(find.text('Dana darurat'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalDetailScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelola'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalsScreen), findsOneWidget);
  });

  testWidgets('SummaryScreen budget card shows top 3 sorted budgets and opens BudgetsScreen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = await _createDb(withData: true);
    addTearDown(db.close);
    final repo = TanggalTuaRepository(db);
    await repo.upsertBudget(
      categoryId: 'cat-makan',
      period: BudgetPeriod.week,
      amount: 90000, // spent 100k -> lewat Rp 10rb
    );
    await repo.upsertBudget(
      categoryId: 'cat-jajan',
      period: BudgetPeriod.week,
      amount: 30000, // spent 25k -> hampir habis
    );
    await repo.upsertBudget(
      categoryId: 'cat-transport',
      period: BudgetPeriod.week,
      amount: 100000, // spent 15k (orphan) -> aman
    );
    await repo.upsertBudget(
      categoryId: 'cat-belanja',
      period: BudgetPeriod.month,
      amount: 200000, // 0% -> omitted from top 3
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, disableAnimations: true));
    await tester.pumpAndSettle();

    final cardFinder = find.byKey(const ValueKey('summary_budgets_card'));
    await tester.scrollUntilVisible(
      cardFinder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Lihat semua'), findsOneWidget);
    expect(find.text('Lewat Rp 10rb dari anggaran'), findsOneWidget);
    expect(find.text('Hampir habis: sisa Rp 5rb'), findsOneWidget);
    expect(find.text('Sisa Rp 85rb dari Rp 100rb'), findsOneWidget);
    expect(find.text('Belanja'), findsNothing);

    await tester.tap(find.text('Lihat semua'));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetsScreen), findsOneWidget);
  });

  testWidgets(
    'SummaryScreen renders orphan in Total keluar, toggles Insight, jumps to filtered History, supports chart tap/drag without blocking vertical scroll',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createDb(withData: true);
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, disableAnimations: true));
      await tester.pumpAndSettle();

      // 100rb + 25rb + 15rb (orphan) = 140rb; active 50rb stays in Ditabung
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('summary_total_expense'))).data,
        'Rp 140.000',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('summary_saved'))).data,
        'Rp 50.000',
      );
      // 2-column layout on 390px: Total masuk and Selisih share row; Rata-rata per hari sits below
      final incomeY = tester.getCenter(find.text('Total masuk')).dy;
      final netY = tester.getCenter(find.text('Selisih')).dy;
      final avgY = tester.getCenter(find.text('Rata-rata per hari')).dy;
      expect((incomeY - netY).abs(), lessThan(2.0));
      expect(avgY, greaterThan(incomeY + 10));

      // Expand Insight explanation
      final whyFinder = find.text('Kenapa muncul?').first;
      await tester.scrollUntilVisible(whyFinder, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(whyFinder);
      await tester.pumpAndSettle();
      expect(find.textContaining('Rp '), findsWidgets);

      // Scroll to DailyExpenseChart and test tap + horizontal drag + vertical scroll
      final canvasFinder = find.byKey(const ValueKey('daily_expense_canvas'));
      await tester.scrollUntilVisible(canvasFinder, 250, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      final captionBefore = tester
          .widget<Text>(find.byKey(const ValueKey('daily_chart_caption')))
          .data;
      expect(captionBefore, contains('Minggu, 22 Nov'));

      final rect = tester.getRect(canvasFinder);
      // Tap Monday (left edge) -> Rp 100rb
      await tester.tapAt(Offset(rect.left + 12, rect.center.dy));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('daily_chart_caption'))).data,
        contains('Senin, 16 Nov'),
      );

      // Horizontal drag across chart to Wednesday (~3/7 width)
      await tester.dragFrom(
        Offset(rect.left + 12, rect.center.dy),
        Offset(rect.width * 0.34, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('daily_chart_caption'))).data,
        contains('Rabu, 18 Nov'),
      );

      // Vertical drag starting on chart still scrolls the parent ListView
      final listBefore = tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
      await tester.dragFrom(rect.center, const Offset(0, 220));
      await tester.pumpAndSettle();
      final listAfter = tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
      expect(listAfter, lessThan(listBefore));

      // Switch to Bulan mode
      await tester.scrollUntilVisible(
        find.text('Bulan'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Bulan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bulan'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);

      // Tap Donut legend row -> sets HistoryQueryFilter & switches to Riwayat tab (index 1)
      final makanLegend = find.text('Makan').last;
      await tester.ensureVisible(makanLegend);
      await tester.pumpAndSettle();
      await tester.tap(makanLegend);
      await tester.pumpAndSettle();
      expect(container.read(activeTabProvider), 1);
      final q = container.read(historyQueryFilterProvider);
      expect(q.categoryId, 'cat-makan');
      expect(q.startDate, '2026-11-01');
      expect(q.endDate, '2026-11-30');
    },
  );
}
