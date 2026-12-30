import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/summary.dart';

TransactionRecord _tx({
  required String id,
  required TransactionType type,
  required int amount,
  required String date,
  String? categoryId = 'cat-makan',
  String? goalId,
}) {
  return TransactionRecord(
    id: id,
    type: type,
    amount: amount,
    categoryId: categoryId,
    goalId: goalId,
    note: id,
    date: date,
    occurredAt: '${date}T09:00:00Z',
    source: TransactionSource.quick,
    createdAt: '${date}T09:00:00Z',
    updatedAt: '${date}T09:00:00Z',
  );
}

void main() {
  test('getPeriodRange and shiftPeriod handle Monday weeks and month boundaries', () {
    final week = getPeriodRange(PeriodKind.week, '2026-11-22'); // Sunday
    expect(week.start, '2026-11-16');
    expect(week.end, '2026-11-22');
    expect(week.label, '16\u201322 Nov');

    final nextWeek = shiftPeriod(week, 2);
    expect(nextWeek.start, '2026-11-30');
    expect(nextWeek.end, '2026-12-06');
    expect(nextWeek.label, '30 Nov\u20136 Des');

    final dec = getPeriodRange(PeriodKind.month, '2026-12-15');
    expect(dec.start, '2026-12-01');
    expect(dec.end, '2026-12-31');
    expect(dec.label, 'Desember 2026');

    final jan = shiftPeriod(dec, 1);
    expect(jan.start, '2027-01-01');
    expect(jan.end, '2027-01-31');
    expect(jan.label, 'Januari 2027');

    final nov = shiftPeriod(dec, -1);
    expect(nov.start, '2026-11-01');
    expect(nov.end, '2026-11-30');
    expect(nov.label, 'November 2026');
  });

  test('canGoPreviousPeriod and canGoNextPeriod enforce openingDate and today bounds', () {
    final cur = getPeriodRange(PeriodKind.week, '2026-11-22');
    expect(canGoPreviousPeriod(cur, '2026-11-16'), isFalse);
    expect(canGoPreviousPeriod(cur, '2026-11-15'), isTrue);
    expect(canGoNextPeriod(cur, '2026-11-22'), isFalse);
    expect(canGoNextPeriod(cur, '2026-11-23'), isTrue);
  });

  test('summarize allocates largest-remainder 100%, skips adjustment, and handles orphan goalId', () {
    final range = getPeriodRange(PeriodKind.week, '2026-11-22');
    final txs = [
      _tx(id: 'a', type: TransactionType.expense, amount: 10000, date: '2026-11-16', categoryId: 'cat-makan'),
      _tx(id: 'b', type: TransactionType.expense, amount: 10000, date: '2026-11-17', categoryId: 'cat-jajan'),
      _tx(id: 'c', type: TransactionType.expense, amount: 10000, date: '2026-11-18', categoryId: null),
      _tx(id: 'adj', type: TransactionType.adjustment, amount: -50000, date: '2026-11-18', categoryId: null),
      _tx(id: 'inc', type: TransactionType.income, amount: 100000, date: '2026-11-19', categoryId: 'cat-kiriman-ortu'),
      _tx(id: 'sav-active', type: TransactionType.expense, amount: 40000, date: '2026-11-20', categoryId: 'cat-tabungan', goalId: 'goal-1'),
      _tx(id: 'sav-withdraw', type: TransactionType.income, amount: 10000, date: '2026-11-21', categoryId: 'cat-tarik-tabungan', goalId: 'goal-1'),
      _tx(id: 'sav-orphan', type: TransactionType.expense, amount: 15000, date: '2026-11-22', categoryId: 'cat-transport', goalId: 'goal-missing'),
    ];

    final summaryLoaded = summarize(
      transactions: txs,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-18',
      existingGoalIds: {'goal-1'},
    );
    expect(summaryLoaded.totalExpense, 45000);
    expect(summaryLoaded.totalIncome, 100000);
    expect(summaryLoaded.net, 55000);
    expect(summaryLoaded.saved, 30000);
    expect(summaryLoaded.txCount, 5);
    expect(summaryLoaded.daysCounted, 5); // Nov 18..22
    expect(summaryLoaded.avgPerDay, 9000);
    expect(
      summaryLoaded.byCategory.map((e) => e.categoryId),
      contains('cat-lainnya-expense'),
    );
    expect(
      summaryLoaded.byCategory.fold<int>(0, (s, c) => s + c.percent),
      100,
    );

    // Fail-closed when existingGoalIds is null: orphan treated as linked savings
    final summaryUnknown = summarize(
      transactions: txs,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-18',
    );
    expect(summaryUnknown.totalExpense, 30000);
    expect(summaryUnknown.saved, 45000);
    expect(
      summaryUnknown.byCategory.fold<int>(0, (s, c) => s + c.percent),
      100,
    );
  });

  test('comparePeriods uses fair ongoing window, <5% threshold, and empty previous copy', () {
    final curRange = getPeriodRange(PeriodKind.week, '2026-11-18'); // Mon 16..Sun 22
    final prevRange = shiftPeriod(curRange, -1); // Mon 9..Sun 15
    final txs = [
      // Prev Mon..Wed = 100rb; Thu..Sun = 500rb (ignored when comparing ongoing Mon..Wed)
      _tx(id: 'p1', type: TransactionType.expense, amount: 100000, date: '2026-11-09'),
      _tx(id: 'p2', type: TransactionType.expense, amount: 500000, date: '2026-11-14'),
      // Cur Mon..Wed = 130rb
      _tx(id: 'c1', type: TransactionType.expense, amount: 130000, date: '2026-11-17'),
    ];
    final cur = summarize(transactions: txs, range: curRange, today: '2026-11-18', openingDate: '2026-11-01');
    final prev = summarize(transactions: txs, range: prevRange, today: '2026-11-18', openingDate: '2026-11-01');
    final cmp = comparePeriods(cur, prev, '2026-11-18');
    expect(cmp.deltaPct, 30);
    expect(cmp.text, 'Naik 30% dari minggu lalu (Rp 130rb vs Rp 100rb)');

    final near = summarize(
      transactions: [
        _tx(id: 'p', type: TransactionType.expense, amount: 100000, date: '2026-11-09'),
        _tx(id: 'c', type: TransactionType.expense, amount: 103000, date: '2026-11-16'),
      ],
      range: curRange,
      today: '2026-11-18',
      openingDate: '2026-11-01',
    );
    expect(comparePeriods(near, prev, '2026-11-18').text, 'Hampir sama dengan minggu lalu');

    final emptyPrev = summarize(
      transactions: const [],
      range: prevRange,
      today: '2026-11-18',
      openingDate: '2026-11-01',
    );
    expect(
      comparePeriods(cur, emptyPrev, '2026-11-18').text,
      'Belum ada catatan pengeluaran di minggu lalu',
    );
  });
}
