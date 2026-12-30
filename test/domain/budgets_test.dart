import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/budgets.dart';
import 'package:tanggaltua/domain/models.dart';

TransactionRecord _tx({
  required String id,
  TransactionType type = TransactionType.expense,
  required int amount,
  String? categoryId = 'cat-makan',
  String? goalId,
  String date = '2026-11-22',
}) {
  return TransactionRecord(
    id: id,
    type: type,
    amount: amount,
    categoryId: categoryId,
    goalId: goalId,
    note: 'tx-$id',
    date: date,
    occurredAt: '${date}T10:00:00Z',
    source: TransactionSource.quick,
    createdAt: '${date}T10:00:00Z',
    updatedAt: '${date}T10:00:00Z',
  );
}

BudgetRecord _budget({
  String categoryId = 'cat-makan',
  BudgetPeriod period = BudgetPeriod.month,
  int amount = 100000,
}) {
  return BudgetRecord(
    categoryId: categoryId,
    period: period,
    amount: amount,
    createdAt: '2026-11-01T00:00:00Z',
    updatedAt: '2026-11-01T00:00:00Z',
  );
}

void main() {
  test('BudgetRecord supports copyWith and value equality', () {
    final a = _budget();
    final b = a.copyWith(amount: 100000);
    final c = a.copyWith(period: BudgetPeriod.week, amount: 50000);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(c.period, BudgetPeriod.week);
    expect(c.amount, 50000);
    expect(c, isNot(a));
  });

  test('getBudgetWindowRange covers month-boundary weeks cleanly', () {
    // 2026-12-01 is Tuesday; week starts 2026-11-30 (Mon) and ends 2026-12-06.
    final win1 = getBudgetWindowRange('2026-12-01');
    expect(win1.start, '2026-11-30');
    expect(win1.end, '2026-12-31');

    // 2026-11-30 is Monday; week ends 2026-12-06.
    final win2 = getBudgetWindowRange('2026-11-30');
    expect(win2.start, '2026-11-01');
    expect(win2.end, '2026-12-06');
  });

  test('evaluateBudget uses exact integer 80% and 100% thresholds', () {
    const today = '2026-11-22'; // 9 days left in November (22..30)
    final budget = _budget(amount: 100000);

    final aman = evaluateBudget(
      budget: budget,
      transactions: [_tx(id: '1', amount: 79999)],
      today: today,
      existingGoalIds: const {},
    );
    expect(aman.status, BudgetStatus.aman);
    expect(aman.remaining, 20001);
    expect(aman.daysLeftInPeriod, 9);
    // floor(20001 / 9) = 2222 -> floored to 1000 = 2000
    expect(aman.perHari, 2000);
    expect(aman.perHariText, 'sekitar Rp 2rb per hari');
    expect(aman.statusText, 'Sisa Rp 20rb dari Rp 100rb');

    final hampir = evaluateBudget(
      budget: budget,
      transactions: [_tx(id: '2', amount: 80000)],
      today: today,
      existingGoalIds: const {},
    );
    expect(hampir.status, BudgetStatus.hampir);
    expect(hampir.statusText, 'Hampir habis: sisa Rp 20rb');

    final habis = evaluateBudget(
      budget: budget,
      transactions: [_tx(id: '3', amount: 100000)],
      today: today,
      existingGoalIds: const {},
    );
    expect(habis.status, BudgetStatus.habis);
    expect(habis.perHari, 0);
    expect(habis.perHariText, isNull);
    expect(habis.statusText, 'Anggaran habis');

    final lewat = evaluateBudget(
      budget: budget,
      transactions: [_tx(id: '4', amount: 113000)],
      today: today,
      existingGoalIds: const {},
    );
    expect(lewat.status, BudgetStatus.habis);
    expect(lewat.remaining, -13000);
    expect(lewat.perHariText, isNull);
    expect(lewat.statusText, 'Lewat Rp 13rb dari anggaran');
  });

  test('evaluateBudget handles week period, perHari < 1000, and goal linkage rules', () {
    // 2026-11-22 is Sunday (week: 2026-11-16..2026-11-22, 1 day left).
    final weekly = _budget(
      categoryId: 'cat-jajan',
      period: BudgetPeriod.week,
      amount: 50000,
    );
    final txs = [
      _tx(id: 'in-week', amount: 10000, categoryId: 'cat-jajan', date: '2026-11-16'),
      _tx(id: 'out-week', amount: 25000, categoryId: 'cat-jajan', date: '2026-11-15'),
      _tx(id: 'income', type: TransactionType.income, amount: 50000, categoryId: 'cat-jajan', date: '2026-11-20'),
      _tx(id: 'adj', type: TransactionType.adjustment, amount: 5000, categoryId: 'cat-jajan', date: '2026-11-20'),
      _tx(id: 'active-goal', amount: 15000, categoryId: 'cat-jajan', goalId: 'goal-1', date: '2026-11-21'),
      _tx(id: 'orphan-goal', amount: 5000, categoryId: 'cat-jajan', goalId: 'goal-gone', date: '2026-11-22'),
    ];

    final loaded = evaluateBudget(
      budget: weekly,
      transactions: txs,
      today: '2026-11-22',
      existingGoalIds: const {'goal-1'},
    );
    // 10000 + 5000 (orphan) = 15000
    expect(loaded.spent, 15000);
    expect(loaded.remaining, 35000);
    expect(loaded.daysLeftInPeriod, 1);
    expect(loaded.perHari, 35000);
    expect(loaded.perHariText, 'sekitar Rp 35rb per hari');

    // Fail-closed when goalIds are still loading/error (null)
    final failClosed = evaluateBudget(
      budget: weekly,
      transactions: txs,
      today: '2026-11-22',
      existingGoalIds: null,
    );
    expect(failClosed.spent, 10000);

    // Remaining < 1000 hides perHariText
    final smallRem = evaluateBudget(
      budget: _budget(amount: 10000),
      transactions: [_tx(id: 's', amount: 9500)],
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(smallRem.perHari, 0);
    expect(smallRem.perHariText, isNull);
  });

  test('evaluateAllBudgets sorts by ratio desc, spent desc, categoryId asc', () {
    final budgets = [
      _budget(categoryId: 'cat-z', amount: 100000),
      _budget(categoryId: 'cat-a', amount: 100000),
      _budget(categoryId: 'cat-big', amount: 200000),
      _budget(categoryId: 'cat-top', amount: 50000),
    ];
    final txs = [
      _tx(id: '1', categoryId: 'cat-z', amount: 50000), // 0.5, 50k
      _tx(id: '2', categoryId: 'cat-a', amount: 50000), // 0.5, 50k
      _tx(id: '3', categoryId: 'cat-big', amount: 100000), // 0.5, 100k
      _tx(id: '4', categoryId: 'cat-top', amount: 45000), // 0.9
    ];

    final sorted = evaluateAllBudgets(
      budgets: budgets,
      transactions: txs,
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(sorted.map((e) => e.budget.categoryId).toList(), [
      'cat-top',
      'cat-big',
      'cat-a',
      'cat-z',
    ]);
  });

  test('detectCrossing covers normal, jump to habis, and already-crossed cases', () {
    expect(detectCrossing(0, 79999, 100000), isNull);
    expect(detectCrossing(50000, 80000, 100000), BudgetCrossing.hampir);
    expect(detectCrossing(80000, 95000, 100000), isNull);
    expect(detectCrossing(80000, 100000, 100000), BudgetCrossing.habis);
    expect(detectCrossing(20000, 120000, 100000), BudgetCrossing.habis);
    expect(detectCrossing(100000, 120000, 100000), isNull);
    expect(detectCrossing(50000, 50000, 100000), isNull);
  });

  test('evaluateBudgetCrossingForNewTx validates type, period, and goal linkage', () {
    final budgets = [_budget(categoryId: 'cat-makan', period: BudgetPeriod.week, amount: 100000)];
    final names = {'cat-makan': 'Makan'};
    final before = [_tx(id: 'b1', amount: 70000, date: '2026-11-18')];

    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'n1', amount: 15000, date: '2026-11-22'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {},
      ),
      'Anggaran Makan hampir habis',
    );

    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'n2', amount: 30000, date: '2026-11-22'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {},
      ),
      'Anggaran Makan habis',
    );

    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'n3', amount: 45000, date: '2026-11-22'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {},
      ),
      'Anggaran Makan lewat Rp 15rb',
    );

    // Ignored: income, adjustment, active goal, out-of-period date
    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'i1', type: TransactionType.income, amount: 50000),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {},
      ),
      isNull,
    );
    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'g1', amount: 50000, goalId: 'goal-1'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {'goal-1'},
      ),
      isNull,
    );
    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'old', amount: 50000, date: '2026-11-10'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {},
      ),
      isNull,
    );

    // Orphan goal tx counts when goalIds loaded, excluded when fail-closed (null)
    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'orph', amount: 20000, goalId: 'goal-gone'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: const {'goal-1'},
      ),
      'Anggaran Makan hampir habis',
    );
    expect(
      evaluateBudgetCrossingForNewTx(
        budgets: budgets,
        transactionsBefore: before,
        createdTx: _tx(id: 'orph', amount: 20000, goalId: 'goal-gone'),
        categoryNames: names,
        today: '2026-11-22',
        existingGoalIds: null,
      ),
      isNull,
    );
  });

  test('formatBudgetHomeAlert picks single most severe alert with +N lagi suffix', () {
    final names = {
      'cat-makan': 'Makan',
      'cat-jajan': 'Jajan',
      'cat-transport': 'Transport',
    };
    final evalsAman = evaluateAllBudgets(
      budgets: [_budget(categoryId: 'cat-makan', amount: 100000)],
      transactions: [_tx(id: '1', amount: 20000)],
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(
      formatBudgetHomeAlert(evaluations: evalsAman, categoryNames: names),
      isNull,
    );

    final evalsOne = evaluateAllBudgets(
      budgets: [
        _budget(categoryId: 'cat-makan', amount: 100000),
        _budget(categoryId: 'cat-transport', amount: 100000),
      ],
      transactions: [
        _tx(id: '1', categoryId: 'cat-makan', amount: 113000),
        _tx(id: '2', categoryId: 'cat-transport', amount: 30000),
      ],
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(
      formatBudgetHomeAlert(evaluations: evalsOne, categoryNames: names),
      'Makan lewat Rp 13rb',
    );

    final evalsTwo = evaluateAllBudgets(
      budgets: [
        _budget(categoryId: 'cat-makan', amount: 100000),
        _budget(categoryId: 'cat-jajan', amount: 100000),
      ],
      transactions: [
        _tx(id: '1', categoryId: 'cat-makan', amount: 113000),
        _tx(id: '2', categoryId: 'cat-jajan', amount: 85000),
      ],
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(
      formatBudgetHomeAlert(evaluations: evalsTwo, categoryNames: names),
      'Makan lewat Rp 13rb · +1 lagi',
    );

    final evalsMulti = evaluateAllBudgets(
      budgets: [
        _budget(categoryId: 'cat-makan', amount: 100000),
        _budget(categoryId: 'cat-jajan', amount: 100000),
        _budget(categoryId: 'cat-transport', amount: 100000),
      ],
      transactions: [
        _tx(id: '1', categoryId: 'cat-makan', amount: 113000),
        _tx(id: '2', categoryId: 'cat-jajan', amount: 100000),
        _tx(id: '3', categoryId: 'cat-transport', amount: 85000),
      ],
      today: '2026-11-22',
      existingGoalIds: const {},
    );
    expect(
      formatBudgetHomeAlert(evaluations: evalsMulti, categoryNames: names),
      'Makan lewat Rp 13rb · +2 lagi',
    );
  });
}
