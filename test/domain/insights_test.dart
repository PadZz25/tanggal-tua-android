import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/insights.dart';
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

const _cats = {
  'cat-makan': 'Makan',
  'cat-jajan': 'Jajan',
  'cat-transport': 'Transport',
  'cat-paketan': 'Paketan',
};

void main() {
  test('orders R4 -> R1 (max 2) -> R2 -> R3 and caps at 3 items', () {
    final range = getPeriodRange(PeriodKind.week, '2026-11-22'); // 16..22
    final prev = shiftPeriod(range, -1); // 9..15
    final txs = [
      // Previous week
      _tx(id: 'pm', type: TransactionType.expense, amount: 100000, date: '2026-11-09', categoryId: 'cat-makan'),
      _tx(id: 'pj', type: TransactionType.expense, amount: 50000, date: '2026-11-10', categoryId: 'cat-jajan'),
      _tx(id: 'pp', type: TransactionType.expense, amount: 60000, date: '2026-11-11', categoryId: 'cat-paketan'),
      // Current week (3 active days: 16, 17, 18 -> leaves zero-spend days too)
      _tx(id: 'cm', type: TransactionType.expense, amount: 180000, date: '2026-11-16', categoryId: 'cat-makan'),
      _tx(id: 'cj', type: TransactionType.expense, amount: 100000, date: '2026-11-17', categoryId: 'cat-jajan'),
      _tx(id: 'ct', type: TransactionType.expense, amount: 40000, date: '2026-11-18', categoryId: 'cat-transport'),
    ];
    final cur = summarize(
      transactions: txs,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-01',
    );
    final items = generateInsights(
      transactions: txs,
      currentSummary: cur,
      previousRange: prev,
      categoryNames: _cats,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      currentBalance: 100000,
      daysLeft: 9,
    );
    expect(items.length, 3);
    expect(items[0].rule, InsightRule.r4);
    expect(items[0].text, contains('cukup untuk'));
    expect(items[1].rule, InsightRule.r1);
    expect(items[1].text, contains('Makan'));
    expect(items[2].rule, InsightRule.r1);
  });

  test('R4 requires 3 active days, ongoing period, and daysLeft > 0', () {
    final range = getPeriodRange(PeriodKind.week, '2026-11-22');
    final prev = shiftPeriod(range, -1);
    final twoDays = [
      _tx(id: 'a', type: TransactionType.expense, amount: 20000, date: '2026-11-20'),
      _tx(id: 'b', type: TransactionType.expense, amount: 20000, date: '2026-11-21'),
    ];
    final cur = summarize(
      transactions: twoDays,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-01',
    );
    final items = generateInsights(
      transactions: twoDays,
      currentSummary: cur,
      previousRange: prev,
      categoryNames: _cats,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      currentBalance: 500000,
      daysLeft: 9,
    );
    expect(items.any((i) => i.rule == InsightRule.r4), isFalse);
    expect(items.any((i) => i.rule == InsightRule.r2), isTrue);
    expect(items.any((i) => i.rule == InsightRule.r3), isTrue);
  });

  test('orphan goalId counts in insights while active goalId and null fail-closed are excluded', () {
    final range = getPeriodRange(PeriodKind.week, '2026-11-22');
    final prev = shiftPeriod(range, -1);
    final txs = [
      _tx(id: 'prev-m', type: TransactionType.expense, amount: 50000, date: '2026-11-10', categoryId: 'cat-makan'),
      _tx(id: 'orphan-m', type: TransactionType.expense, amount: 100000, date: '2026-11-18', categoryId: 'cat-makan', goalId: 'goal-missing'),
      _tx(id: 'active-s', type: TransactionType.expense, amount: 300000, date: '2026-11-19', categoryId: 'cat-makan', goalId: 'goal-1'),
    ];

    final curLoaded = summarize(
      transactions: txs,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      existingGoalIds: {'goal-1'},
    );
    final loadedInsights = generateInsights(
      transactions: txs,
      currentSummary: curLoaded,
      previousRange: prev,
      categoryNames: _cats,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      currentBalance: 500000,
      daysLeft: 9,
      existingGoalIds: {'goal-1'},
    );
    expect(loadedInsights.any((i) => i.rule == InsightRule.r1 && i.text.contains('naik 100%')), isTrue);

    final curUnknown = summarize(
      transactions: txs,
      range: range,
      today: '2026-11-22',
      openingDate: '2026-11-01',
    );
    final unknownInsights = generateInsights(
      transactions: txs,
      currentSummary: curUnknown,
      previousRange: prev,
      categoryNames: _cats,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      currentBalance: 500000,
      daysLeft: 9,
    );
    expect(unknownInsights.any((i) => i.rule == InsightRule.r1 && i.text.contains('turun 100%')), isTrue);
  });

  test('R1 enforces min threshold 20rb week / 50rb month and >= 20% delta', () {
    final week = getPeriodRange(PeriodKind.week, '2026-11-22');
    final prevWeek = shiftPeriod(week, -1);
    final smallTxs = [
      _tx(id: 'p1', type: TransactionType.expense, amount: 10000, date: '2026-11-10', categoryId: 'cat-jajan'),
      _tx(id: 'c1', type: TransactionType.expense, amount: 18000, date: '2026-11-18', categoryId: 'cat-jajan'),
    ];
    final cur = summarize(transactions: smallTxs, range: week, today: '2026-11-22', openingDate: '2026-11-01');
    final items = generateInsights(
      transactions: smallTxs,
      currentSummary: cur,
      previousRange: prevWeek,
      categoryNames: _cats,
      today: '2026-11-22',
      openingDate: '2026-11-01',
      currentBalance: 500000,
      daysLeft: 9,
    );
    expect(items.any((i) => i.rule == InsightRule.r1), isFalse);
  });
}
