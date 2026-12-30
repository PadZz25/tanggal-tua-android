import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/allowance.dart';
import 'package:tanggaltua/domain/budgets.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/insights.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/savings.dart';
import 'package:tanggaltua/domain/streak.dart';
import 'package:tanggaltua/domain/summary.dart';

void main() {
  late AppDatabase db;
  late TanggalTuaRepository repo;

  setUp(() async {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = TanggalTuaRepository(db);
    await ensureSeeded(db, currentToday: '2026-12-28');
  });

  tearDown(() async {
    await db.close();
  });

  test('SQL balance and filtered queries match lib/domain on empty DB', () async {
    final sqlBal = await repo
        .watchBalances(
          openingBalance: 500000,
          openingDate: '2026-12-01',
          today: '2026-12-28',
        )
        .first;
    final dartBal = computeBalances(
      openingBalance: 500000,
      openingDate: '2026-12-01',
      today: '2026-12-28',
      transactions: const [],
    );
    expect(sqlBal, dartBal);
    expect(await repo.watchTodayTopTransactions('2026-12-28').first, isEmpty);
    expect(
      await repo.watchTransactions(filterType: TransactionType.expense).first,
      isEmpty,
    );
  });

  test('SQL balance, top-3 today, and filter queries match lib/domain across edge cases', () async {
    const openingBalance = 1000000;
    const openingDate = '2026-12-10';
    const today = '2026-12-28';

    final fixtures = [
      // Before openingDate (ignored in balance and spentToday)
      const TransactionRecord(
        id: 'before-1',
        type: TransactionType.expense,
        amount: 45000,
        categoryId: 'cat-makan',
        note: 'Sebelum opening',
        date: '2026-12-09',
        occurredAt: '2026-12-09T10:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-09T10:00:00Z',
        updatedAt: '2026-12-09T10:00:00Z',
      ),
      const TransactionRecord(
        id: 'before-2',
        type: TransactionType.income,
        amount: 300000,
        categoryId: 'cat-kiriman-ortu',
        note: 'Pemasukan lama',
        date: '2026-12-01',
        occurredAt: '2026-12-01T08:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-01T08:00:00Z',
        updatedAt: '2026-12-01T08:00:00Z',
      ),
      // Exactly on openingDate (included in balance)
      const TransactionRecord(
        id: 'open-1',
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'cat-jajan',
        note: 'Pas opening',
        date: openingDate,
        occurredAt: '2026-12-10T09:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-10T09:00:00Z',
        updatedAt: '2026-12-10T09:00:00Z',
      ),
      // Positive and negative adjustments
      const TransactionRecord(
        id: 'adj-pos',
        type: TransactionType.adjustment,
        amount: 15000,
        categoryId: null,
        note: 'Koreksi naik',
        date: '2026-12-15',
        occurredAt: '2026-12-15T12:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-15T12:00:00Z',
        updatedAt: '2026-12-15T12:00:00Z',
      ),
      const TransactionRecord(
        id: 'adj-neg',
        type: TransactionType.adjustment,
        amount: -7500,
        categoryId: null,
        note: 'Koreksi turun',
        date: today,
        occurredAt: '2026-12-28T07:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T07:00:00Z',
        updatedAt: '2026-12-28T07:00:00Z',
      ),
      // Savings transfer on today (reduces balance, NOT spentToday)
      const TransactionRecord(
        id: 'sav-today',
        type: TransactionType.expense,
        amount: 100000,
        categoryId: 'cat-tabungan',
        goalId: 'goal-laptop',
        note: 'Setor laptop',
        date: today,
        occurredAt: '2026-12-28T08:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T08:00:00Z',
        updatedAt: '2026-12-28T08:00:00Z',
      ),
      // Orphan savings transfer on today (goal does not exist -> counts as spentToday)
      const TransactionRecord(
        id: 'sav-orphan',
        type: TransactionType.expense,
        amount: 15000,
        categoryId: 'cat-makan',
        goalId: 'goal-missing',
        note: 'Eks tabungan',
        date: today,
        occurredAt: '2026-12-28T08:30:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T08:30:00Z',
        updatedAt: '2026-12-28T08:30:00Z',
      ),
      // Savings withdrawal on another day (increases balance)
      const TransactionRecord(
        id: 'sav-withdraw',
        type: TransactionType.income,
        amount: 40000,
        categoryId: 'cat-tarik-tabungan',
        goalId: 'goal-laptop',
        note: 'Tarik laptop',
        date: '2026-12-20',
        occurredAt: '2026-12-20T10:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-20T10:00:00Z',
        updatedAt: '2026-12-20T10:00:00Z',
      ),
      // Regular expenses & income on today (4 items to test LIMIT 3 ordering)
      const TransactionRecord(
        id: 'today-1',
        type: TransactionType.expense,
        amount: 12000,
        categoryId: 'cat-jajan',
        note: 'Kopi',
        date: today,
        occurredAt: '2026-12-28T09:00:00Z',
        source: TransactionSource.template,
        createdAt: '2026-12-28T09:00:00Z',
        updatedAt: '2026-12-28T09:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-2',
        type: TransactionType.income,
        amount: 250000,
        categoryId: 'cat-gaji-freelance',
        note: 'Freelance',
        date: today,
        occurredAt: '2026-12-28T11:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-28T11:00:00Z',
        updatedAt: '2026-12-28T11:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-3',
        type: TransactionType.expense,
        amount: 18000,
        categoryId: 'cat-makan',
        note: 'Geprek',
        date: today,
        occurredAt: '2026-12-28T13:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-28T13:00:00Z',
        updatedAt: '2026-12-28T13:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-4',
        type: TransactionType.expense,
        amount: 2000,
        categoryId: 'cat-transport',
        note: 'Parkir',
        date: today,
        occurredAt: '2026-12-28T14:00:00Z',
        source: TransactionSource.template,
        createdAt: '2026-12-28T14:00:00Z',
        updatedAt: '2026-12-28T14:00:00Z',
      ),
    ];

    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'goal-laptop',
            name: 'Laptop',
            targetAmount: 5000000,
            startDate: '2026-12-01',
            deadline: '2027-06-01',
            status: 'active',
            createdAt: '2026-12-01T00:00:00Z',
          ),
        );
    await db.batch((b) {
      b.insertAll(db.transactions, fixtures.map(transactionToCompanion).toList());
    });

    final all = await repo.getAllTransactions();
    final expectedBalances = computeBalances(
      openingBalance: openingBalance,
      openingDate: openingDate,
      today: today,
      transactions: all,
      existingGoalIds: {'goal-laptop'},
    );
    final sqlBalances = await repo
        .watchBalances(
          openingBalance: openingBalance,
          openingDate: openingDate,
          today: today,
        )
        .first;
    expect(sqlBalances, expectedBalances);
    expect(sqlBalances.spentToday, 47000);

    final sqlTop3 = await repo.watchTodayTopTransactions(today, limit: 3).first;
    final dartTop3 = all.where((t) => t.date == today).take(3).toList();
    expect(sqlTop3, dartTop3);
    expect(sqlTop3.map((t) => t.id), ['today-4', 'today-3', 'today-2']);

    for (final filter in TransactionType.values) {
      final sqlFiltered = await repo
          .watchTransactions(filterType: filter)
          .first;
      final dartFiltered = all.where((t) => t.type == filter).toList();
      expect(sqlFiltered, dartFiltered);
    }

    final sqlExpenseWithAdj = await repo
        .watchTransactions(
          filterType: TransactionType.expense,
          includeSignedAdjustments: true,
        )
        .first;
    expect(sqlExpenseWithAdj.map((t) => t.id), contains('adj-neg'));
    expect(sqlExpenseWithAdj.map((t) => t.id), isNot(contains('adj-pos')));

    final sqlIncomeWithAdj = await repo
        .watchTransactions(
          filterType: TransactionType.income,
          includeSignedAdjustments: true,
        )
        .first;
    expect(sqlIncomeWithAdj.map((t) => t.id), contains('adj-pos'));
    expect(sqlIncomeWithAdj.map((t) => t.id), isNot(contains('adj-neg')));

    // Date-range and category filtering (including null fallback for cat-lainnya-expense)
    await db.into(db.transactions).insert(
          transactionToCompanion(
            const TransactionRecord(
              id: 'null-cat-exp',
              type: TransactionType.expense,
              amount: 9000,
              categoryId: null,
              note: 'Tanpa kategori',
              date: '2026-12-20',
              occurredAt: '2026-12-20T12:00:00Z',
              source: TransactionSource.form,
              createdAt: '2026-12-20T12:00:00Z',
              updatedAt: '2026-12-20T12:00:00Z',
            ),
          ),
        );
    final sqlRange = await repo
        .watchTransactionsInDateRange('2026-12-15', '2026-12-20')
        .first;
    final dartRange = (await repo.getAllTransactions())
        .where((t) => t.date.compareTo('2026-12-15') >= 0 && t.date.compareTo('2026-12-20') <= 0)
        .toList();
    expect(sqlRange, dartRange);

    final sqlNullCat = await repo
        .watchTransactions(
          categoryId: 'cat-lainnya-expense',
          startDate: '2026-12-15',
          endDate: '2026-12-28',
        )
        .first;
    expect(sqlNullCat.map((t) => t.id), ['null-cat-exp']);
  });

  test('benchmark: 1000 transactions Ringkasan range query + summarize + insights', () async {
    final cats = ['cat-makan', 'cat-jajan', 'cat-transport', 'cat-paketan'];
    final rows = <TransactionsCompanion>[];
    for (var i = 0; i < 1000; i++) {
      final date = addDays('2026-12-28', -(i % 120));
      final isIncome = i % 10 == 0;
      rows.add(
        TransactionsCompanion.insert(
          id: 'bench-$i',
          type: isIncome ? 'income' : 'expense',
          amount: isIncome ? 150000 : 10000 + (i % 7) * 5000,
          categoryId: Value(isIncome ? 'cat-kiriman-ortu' : cats[i % cats.length]),
          note: 'Dummy $i',
          date: date,
          occurredAt: '${date}T10:${(i % 60).toString().padLeft(2, '0')}:00Z',
          source: 'quick',
          createdAt: '${date}T10:00:00Z',
          updatedAt: '${date}T10:00:00Z',
        ),
      );
    }
    await db.batch((b) => b.insertAll(db.transactions, rows));

    final curRange = getPeriodRange(PeriodKind.month, '2026-12-28');
    final prevRange = shiftPeriod(curRange, -1);
    final sw = Stopwatch()..start();
    final windowRows = await repo
        .watchTransactionsInDateRange(prevRange.start, curRange.end)
        .first;
    final curSum = summarize(
      transactions: windowRows,
      range: curRange,
      today: '2026-12-28',
      openingDate: '2026-08-01',
      existingGoalIds: const {},
    );
    final prevSum = summarize(
      transactions: windowRows,
      range: prevRange,
      today: '2026-12-28',
      openingDate: '2026-08-01',
      existingGoalIds: const {},
    );
    final cmp = comparePeriods(curSum, prevSum, '2026-12-28');
    final ins = generateInsights(
      transactions: windowRows,
      currentSummary: curSum,
      previousRange: prevRange,
      categoryNames: const {
        'cat-makan': 'Makan',
        'cat-jajan': 'Jajan',
        'cat-transport': 'Transport',
        'cat-paketan': 'Paketan',
      },
      today: '2026-12-28',
      openingDate: '2026-08-01',
      currentBalance: 450000,
      daysLeft: 4,
      existingGoalIds: const {},
    );
    sw.stop();

    // ignore: avoid_print
    print(
      'BENCHMARK 1000tx Ringkasan: window=${windowRows.length} rows, total=${sw.elapsedMilliseconds}ms (${sw.elapsedMicroseconds}us), insights=${ins.length}, cmp=${cmp.text}',
    );
    expect(windowRows.length, greaterThan(0));
    expect(curSum.totalExpense, greaterThan(0));
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  test('SQL logged transaction dates and day_marks CRUD match domain streak', () async {
    const today = '2026-12-28';
    await db.batch((b) {
      b.insertAll(db.transactions, [
        transactionToCompanion(
          TransactionRecord(
            id: 's-1',
            type: TransactionType.expense,
            amount: 10000,
            categoryId: 'cat-makan',
            note: 'Makan',
            date: addDays(today, -3),
            occurredAt: '${addDays(today, -3)}T10:00:00Z',
            source: TransactionSource.quick,
            createdAt: '${addDays(today, -3)}T10:00:00Z',
            updatedAt: '${addDays(today, -3)}T10:00:00Z',
          ),
        ),
        transactionToCompanion(
          TransactionRecord(
            id: 's-2',
            type: TransactionType.income,
            amount: 100000,
            categoryId: 'cat-kiriman-ortu',
            goalId: 'goal-1',
            note: 'Tarik target',
            date: addDays(today, -2),
            occurredAt: '${addDays(today, -2)}T10:00:00Z',
            source: TransactionSource.form,
            createdAt: '${addDays(today, -2)}T10:00:00Z',
            updatedAt: '${addDays(today, -2)}T10:00:00Z',
          ),
        ),
        transactionToCompanion(
          TransactionRecord(
            id: 's-adj',
            type: TransactionType.adjustment,
            amount: 5000,
            categoryId: null,
            note: 'Koreksi',
            date: addDays(today, -1),
            occurredAt: '${addDays(today, -1)}T10:00:00Z',
            source: TransactionSource.form,
            createdAt: '${addDays(today, -1)}T10:00:00Z',
            updatedAt: '${addDays(today, -1)}T10:00:00Z',
          ),
        ),
      ]);
    });

    final yesterday = addDays(today, -1);
    final markedYesterday = await repo.markNoSpendDay(yesterday);
    final markedToday = await repo.markNoSpendDay(today);

    final txDates = await repo.watchLoggedTransactionDates().first;
    final txDatesOnce = await repo.getLoggedTransactionDates();
    final marks = await repo.watchDayMarks().first;
    final allTxs = await repo.getAllTransactions();

    expect(txDates, txDatesOnce);
    expect(txDates, {addDays(today, -3), addDays(today, -2)});

    final sqlSummary = computeStreakFromDates(
      loggedDates: {
        ...txDates,
        for (final m in marks)
          if (m.kind == 'no_spend') m.date,
      },
      today: today,
    );
    final domainSummary = computeStreak(
      transactions: allTxs,
      dayMarks: marks,
      today: today,
    );
    expect(sqlSummary, domainSummary);
    expect(sqlSummary.currentStreak, 4);

    // removeDayMark returns removed record and null when missing
    final removed = await repo.removeDayMark(today);
    expect(removed, markedToday);
    expect(await repo.removeDayMark(today), isNull);

    // restoreDayMark keeps exact original createdAt
    await repo.restoreDayMark(removed!);
    final afterRestore = await repo.getAllDayMarks();
    expect(
      afterRestore.firstWhere((m) => m.date == today).createdAt,
      markedToday.createdAt,
    );
    expect(
      afterRestore.firstWhere((m) => m.date == yesterday),
      markedYesterday,
    );
  });

  test('SQL budget window expenses and CRUD match lib/domain budgets', () async {
    // 2026-12-01 is Tuesday; week starts 2026-11-30 (crosses month boundary).
    const today = '2026-12-01';
    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'goal-b1',
            name: 'Tabungan',
            targetAmount: 1000000,
            startDate: '2026-11-01',
            deadline: '2027-06-01',
            status: 'active',
            createdAt: '2026-11-01T00:00:00Z',
          ),
        );

    final created = await repo.upsertBudget(
      categoryId: 'cat-makan',
      period: BudgetPeriod.week,
      amount: 100000,
    );
    await repo.upsertBudget(
      categoryId: 'cat-jajan',
      period: BudgetPeriod.month,
      amount: 50000,
    );

    // Updating keeps original createdAt
    final updated = await repo.upsertBudget(
      categoryId: 'cat-makan',
      period: BudgetPeriod.week,
      amount: 120000,
    );
    expect(updated.createdAt, created.createdAt);
    expect(updated.amount, 120000);

    // Rejects system, income, and out-of-range budgets
    await expectLater(
      repo.upsertBudget(
        categoryId: 'cat-tabungan',
        period: BudgetPeriod.month,
        amount: 50000,
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.upsertBudget(
        categoryId: 'cat-kiriman-ortu',
        period: BudgetPeriod.month,
        amount: 50000,
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.upsertBudget(
        categoryId: 'cat-makan',
        period: BudgetPeriod.month,
        amount: 500,
      ),
      throwsArgumentError,
    );

    await db.batch((b) {
      b.insertAll(db.transactions, [
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-week-prev-month',
            type: TransactionType.expense,
            amount: 25000,
            categoryId: 'cat-makan',
            note: 'Senin akhir Nov',
            date: '2026-11-30',
            occurredAt: '2026-11-30T12:00:00Z',
            source: TransactionSource.quick,
            createdAt: '2026-11-30T12:00:00Z',
            updatedAt: '2026-11-30T12:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-outside-week',
            type: TransactionType.expense,
            amount: 40000,
            categoryId: 'cat-makan',
            note: 'Minggu lalu',
            date: '2026-11-29',
            occurredAt: '2026-11-29T12:00:00Z',
            source: TransactionSource.quick,
            createdAt: '2026-11-29T12:00:00Z',
            updatedAt: '2026-11-29T12:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-today',
            type: TransactionType.expense,
            amount: 20000,
            categoryId: 'cat-makan',
            note: 'Selasa',
            date: today,
            occurredAt: '2026-12-01T12:00:00Z',
            source: TransactionSource.quick,
            createdAt: '2026-12-01T12:00:00Z',
            updatedAt: '2026-12-01T12:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-income',
            type: TransactionType.income,
            amount: 90000,
            categoryId: 'cat-jajan',
            note: 'Masuk',
            date: today,
            occurredAt: '2026-12-01T13:00:00Z',
            source: TransactionSource.quick,
            createdAt: '2026-12-01T13:00:00Z',
            updatedAt: '2026-12-01T13:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-adj',
            type: TransactionType.adjustment,
            amount: -10000,
            categoryId: 'cat-jajan',
            note: 'Koreksi',
            date: today,
            occurredAt: '2026-12-01T14:00:00Z',
            source: TransactionSource.form,
            createdAt: '2026-12-01T14:00:00Z',
            updatedAt: '2026-12-01T14:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-active-goal',
            type: TransactionType.expense,
            amount: 30000,
            categoryId: 'cat-jajan',
            goalId: 'goal-b1',
            note: 'Setor target',
            date: today,
            occurredAt: '2026-12-01T15:00:00Z',
            source: TransactionSource.form,
            createdAt: '2026-12-01T15:00:00Z',
            updatedAt: '2026-12-01T15:00:00Z',
          ),
        ),
        transactionToCompanion(
          const TransactionRecord(
            id: 'b-orphan-goal',
            type: TransactionType.expense,
            amount: 12000,
            categoryId: 'cat-jajan',
            goalId: 'goal-missing',
            note: 'Yatim',
            date: today,
            occurredAt: '2026-12-01T16:00:00Z',
            source: TransactionSource.form,
            createdAt: '2026-12-01T16:00:00Z',
            updatedAt: '2026-12-01T16:00:00Z',
          ),
        ),
      ]);
    });

    final budgets = await repo.watchAllBudgets().first;
    final window = getBudgetWindowRange(today);
    final sqlExpenses = await repo.getBudgetWindowExpenses(
      window.start,
      window.end,
    );
    final sqlStreamExpenses = await repo
        .watchBudgetWindowExpenses(window.start, window.end)
        .first;
    expect(sqlExpenses, sqlStreamExpenses);

    final allTxs = await repo.getAllTransactions();
    final sqlEvals = evaluateAllBudgets(
      budgets: budgets,
      transactions: sqlExpenses,
      today: today,
      existingGoalIds: const {'goal-b1'},
    );
    final domainEvals = evaluateAllBudgets(
      budgets: budgets,
      transactions: allTxs,
      today: today,
      existingGoalIds: const {'goal-b1'},
    );
    expect(sqlEvals, domainEvals);
    expect(
      sqlEvals.firstWhere((e) => e.budget.categoryId == 'cat-makan').spent,
      45000,
    );
    expect(
      sqlEvals.firstWhere((e) => e.budget.categoryId == 'cat-jajan').spent,
      12000,
    );

    // Delete returns deleted record, restore keeps exact createdAt and updatedAt
    final deleted = await repo.deleteBudget('cat-makan');
    expect(deleted, updated);
    expect(await repo.deleteBudget('cat-makan'), isNull);
    await repo.restoreBudget(deleted!);
    final afterRestore = await repo.getAllBudgets();
    expect(
      afterRestore.firstWhere((b) => b.categoryId == 'cat-makan'),
      updated,
    );
  });

  test('goals CRUD, atomic deposit/withdraw, no_spend preservation, archive refund, and snapshot undo', () async {
    const today = '2026-12-28';
    await repo.completeOnboarding(
      openingBalance: 500000,
      openingDate: '2026-12-01',
      nextPayday: '2027-01-10',
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 10,
      theme: ThemePreference.light,
    );

    // goalTransactionsProvider returns empty when there are 0 goals.
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final txSub = container.listen(goalTransactionsProvider, (_, _) {});
    addTearDown(txSub.close);
    await container.read(goalsProvider.future);
    expect(await container.read(goalTransactionsProvider.future), isEmpty);

    // Create 3 active goals; 4th is rejected.
    final g1 = await repo.createGoal(
      name: 'Dana darurat',
      targetAmount: 100000,
      deadline: '2027-01-20',
      today: today,
    );
    final g2 = await repo.createGoal(
      name: 'Headset',
      targetAmount: 50000,
      deadline: '2027-01-05',
      today: today,
    );
    final g3 = await repo.createGoal(
      name: 'Jaket',
      targetAmount: 80000,
      deadline: '2027-01-15',
      today: today,
    );
    await expectLater(
      repo.createGoal(
        name: 'Keempat',
        targetAmount: 50000,
        deadline: '2027-01-30',
        today: today,
      ),
      throwsA(isA<StateError>()),
    );

    // Deposit preserves today's no_spend mark, lowers balance, keeps spentToday=0, triggers milestone.
    await repo.markNoSpendDay(today);
    final dep1 = await repo.depositToGoal(
      goalId: g1.id,
      amount: 30000,
      today: today,
    );
    expect(dep1.milestoneReached, 25);
    expect(dep1.newSaved, 30000);
    expect(dep1.transaction.categoryId, 'cat-tabungan');
    expect(dep1.transaction.goalId, g1.id);

    final marksAfterDeposit = await repo.getAllDayMarks();
    expect(marksAfterDeposit.any((m) => m.date == today && m.kind == 'no_spend'), isTrue);

    final balAfterDep = await repo
        .watchBalances(
          openingBalance: 500000,
          openingDate: '2026-12-01',
          today: today,
        )
        .first;
    expect(balAfterDep.currentBalance, 470000);
    expect(balAfterDep.spentToday, 0);

    // Reject deposit exceeding current balance.
    await expectLater(
      repo.depositToGoal(goalId: g1.id, amount: 480000, today: today),
      throwsA(isA<ArgumentError>()),
    );

    // updateGoal recomputes lastMilestone when targetAmount shrinks.
    final updatedG1 = await repo.updateGoal(
      goalId: g1.id,
      name: 'Dana darurat+',
      targetAmount: 60000,
      deadline: '2027-01-25',
      today: today,
    );
    expect(updatedG1.lastMilestone, 50);

    // Withdraw + guard against deleting deposit that would make saved negative.
    final wd1 = await repo.withdrawFromGoal(
      goalId: g1.id,
      amount: 20000,
      today: today,
    );
    expect(wd1.newSaved, 10000);
    expect(wd1.transaction.categoryId, 'cat-tarik-tabungan');
    await expectLater(
      repo.deleteGoalTransaction(goalId: g1.id, txId: dep1.transaction.id),
      throwsA(isA<StateError>()),
    );
    final deletedWd = await repo.deleteGoalTransaction(
      goalId: g1.id,
      txId: wd1.transaction.id,
    );
    expect(deletedWd?.id, wd1.transaction.id);

    // Complete g2 -> cannot permanently delete, can hide to archived without refund.
    await repo.depositToGoal(goalId: g2.id, amount: 50000, today: today);
    final completedG2 = await repo.completeGoalWithPurchase(g2.id);
    expect(completedG2.status, GoalStatus.completed);
    await expectLater(
      repo.deleteGoalPermanently(g2.id),
      throwsA(isA<StateError>()),
    );
    final hiddenG2 = await repo.hideCompletedGoal(g2.id);
    expect(hiddenG2.status, GoalStatus.archived);

    // Archive active g3 with saved=20000 -> auto-refunds 20000 to balance.
    await repo.depositToGoal(goalId: g3.id, amount: 20000, today: today);
    final archivedG3 = await repo.archiveGoal(goalId: g3.id, today: today);
    expect(archivedG3.refundedAmount, 20000);
    expect(archivedG3.refundTx, isNotNull);
    expect(archivedG3.goal.status, GoalStatus.archived);
    final g3Txs = await repo.getGoalTransactionsByGoal(g3.id);
    expect(computeGoalSaved(g3Txs, g3.id), 0);

    // Permanent delete g1 + restoreDeletedGoalSnapshot roundtrip.
    final g1TxsBefore = await repo.getGoalTransactionsByGoal(g1.id);
    final snapshot = await repo.deleteGoalPermanently(g1.id);
    expect(snapshot.goal.id, g1.id);
    expect(snapshot.transactions, g1TxsBefore);
    expect((await repo.getAllGoals()).any((g) => g.id == g1.id), isFalse);
    expect(await repo.getGoalTransactionsByGoal(g1.id), isEmpty);

    await repo.restoreDeletedGoalSnapshot(snapshot);
    expect((await repo.getAllGoals()).any((g) => g.id == g1.id), isTrue);
    expect(await repo.getGoalTransactionsByGoal(g1.id), g1TxsBefore);
  });
}
