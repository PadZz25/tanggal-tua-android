import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import 'dates.dart';
import 'models.dart';
import 'money.dart';
import 'savings.dart';

enum PeriodKind { week, month }

class PeriodRange {
  const PeriodRange({
    required this.kind,
    required this.start,
    required this.end,
    required this.label,
  });

  final PeriodKind kind;
  final String start;
  final String end;
  final String label;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeriodRange &&
          kind == other.kind &&
          start == other.start &&
          end == other.end &&
          label == other.label;

  @override
  int get hashCode => Object.hash(kind, start, end, label);
}

class DailyTotal {
  const DailyTotal({required this.date, required this.expense});

  final String date;
  final int expense;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyTotal && date == other.date && expense == other.expense;

  @override
  int get hashCode => Object.hash(date, expense);
}

class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.amount,
    required this.percent,
  });

  final String categoryId;
  final int amount;
  final int percent;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryTotal &&
          categoryId == other.categoryId &&
          amount == other.amount &&
          percent == other.percent;

  @override
  int get hashCode => Object.hash(categoryId, amount, percent);
}

class PeriodSummary {
  const PeriodSummary({
    required this.range,
    required this.totalExpense,
    required this.totalIncome,
    required this.net,
    required this.saved,
    required this.dailyTotals,
    required this.byCategory,
    required this.avgPerDay,
    required this.daysCounted,
    required this.txCount,
  });

  final PeriodRange range;
  final int totalExpense;
  final int totalIncome;
  final int net;
  final int saved;
  final List<DailyTotal> dailyTotals;
  final List<CategoryTotal> byCategory;
  final int avgPerDay;
  final int daysCounted;
  final int txCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeriodSummary &&
          range == other.range &&
          totalExpense == other.totalExpense &&
          totalIncome == other.totalIncome &&
          net == other.net &&
          saved == other.saved &&
          avgPerDay == other.avgPerDay &&
          daysCounted == other.daysCounted &&
          txCount == other.txCount &&
          listEquals(dailyTotals, other.dailyTotals) &&
          listEquals(byCategory, other.byCategory);

  @override
  int get hashCode => Object.hash(
    range,
    totalExpense,
    totalIncome,
    net,
    saved,
    avgPerDay,
    daysCounted,
    txCount,
    Object.hashAll(dailyTotals),
    Object.hashAll(byCategory),
  );
}

class PeriodComparison {
  const PeriodComparison({
    required this.previousTotal,
    required this.currentTotal,
    required this.deltaPct,
    required this.text,
  });

  final int previousTotal;
  final int currentTotal;
  final int? deltaPct;
  final String? text;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeriodComparison &&
          previousTotal == other.previousTotal &&
          currentTotal == other.currentTotal &&
          deltaPct == other.deltaPct &&
          text == other.text;

  @override
  int get hashCode => Object.hash(previousTotal, currentTotal, deltaPct, text);
}

String _pad2(int n) => n.toString().padLeft(2, '0');

PeriodRange getPeriodRange(PeriodKind kind, String anchorDate) {
  final p = parseDateParts(anchorDate);
  if (kind == PeriodKind.month) {
    final lastDay = daysInMonth(p.year, p.month);
    final start = '${p.year.toString().padLeft(4, '0')}-${_pad2(p.month)}-01';
    final end =
        '${p.year.toString().padLeft(4, '0')}-${_pad2(p.month)}-${_pad2(lastDay)}';
    final monthName = monthsFullId[p.month - 1];
    return PeriodRange(
      kind: PeriodKind.month,
      start: start,
      end: end,
      label: '$monthName ${p.year}',
    );
  }

  // Week starts on Monday (ISO weekday 1..7).
  final offsetFromMonday = getIsoWeekday(anchorDate) - 1;
  final start = addDays(anchorDate, -offsetFromMonday);
  final end = addDays(start, 6);
  return PeriodRange(
    kind: PeriodKind.week,
    start: start,
    end: end,
    label: formatDateRangeLabel(start, end),
  );
}

PeriodRange shiftPeriod(PeriodRange range, int delta) {
  if (range.kind == PeriodKind.week) {
    return getPeriodRange(PeriodKind.week, addDays(range.start, delta * 7));
  }
  final p = parseDateParts(range.start);
  final zeroBasedMonth = p.year * 12 + (p.month - 1) + delta;
  final targetYear = zeroBasedMonth ~/ 12;
  final targetMonth = ((zeroBasedMonth % 12) + 12) % 12 + 1;
  return getPeriodRange(
    PeriodKind.month,
    '${targetYear.toString().padLeft(4, '0')}-${_pad2(targetMonth)}-01',
  );
}

bool canGoPreviousPeriod(PeriodRange range, String openingDate) {
  final prev = shiftPeriod(range, -1);
  return prev.end.compareTo(openingDate) >= 0;
}

bool canGoNextPeriod(PeriodRange range, String today) {
  return range.end.compareTo(today) < 0;
}

List<CategoryTotal> _allocateLargestRemainderPercents(
  List<({String categoryId, int amount})> items,
  int total,
) {
  if (items.isEmpty || total <= 0) return const [];

  final quotas = <({
    int index,
    String categoryId,
    int amount,
    int floorVal,
    double remainder,
  })>[];
  var floorSum = 0;

  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final exact = (item.amount / total) * 100;
    final floorVal = exact.floor();
    floorSum += floorVal;
    quotas.add((
      index: i,
      categoryId: item.categoryId,
      amount: item.amount,
      floorVal: floorVal,
      remainder: exact - floorVal,
    ));
  }

  final leftover = 100 - floorSum;
  final ranked = [...quotas]
    ..sort((a, b) {
      final byRem = b.remainder.compareTo(a.remainder);
      if (byRem != 0) return byRem;
      final byAmt = b.amount.compareTo(a.amount);
      if (byAmt != 0) return byAmt;
      return a.index.compareTo(b.index);
    });
  final bonusSet = ranked.take(leftover).map((q) => q.index).toSet();

  return quotas
      .map(
        (q) => CategoryTotal(
          categoryId: q.categoryId,
          amount: q.amount,
          percent: q.floorVal + (bonusSet.contains(q.index) ? 1 : 0),
        ),
      )
      .toList();
}

PeriodSummary summarize({
  required Iterable<TransactionRecord> transactions,
  required PeriodRange range,
  required String today,
  required String openingDate,
  Set<String>? existingGoalIds,
}) {
  final totalDaysInRange = daysBetween(range.start, range.end) + 1;
  final dailyExpenseMap = <String, int>{};
  for (var i = 0; i < totalDaysInRange; i++) {
    dailyExpenseMap[addDays(range.start, i)] = 0;
  }

  var totalExpense = 0;
  var totalIncome = 0;
  var saved = 0;
  var txCount = 0;
  final categoryTotalsMap = <String, int>{};

  for (final tx in transactions) {
    if (tx.type != TransactionType.expense &&
        tx.type != TransactionType.income) {
      continue;
    }
    if (tx.date.compareTo(range.start) < 0 ||
        tx.date.compareTo(range.end) > 0) {
      continue;
    }

    // Active savings go to `saved`; orphan goalIds fall through as regular expenses/income.
    if (isLinkedGoalTransaction(tx, existingGoalIds)) {
      saved += tx.type == TransactionType.expense ? tx.amount : -tx.amount;
      continue;
    }

    txCount += 1;
    if (tx.type == TransactionType.expense) {
      totalExpense += tx.amount;
      dailyExpenseMap[tx.date] = (dailyExpenseMap[tx.date] ?? 0) + tx.amount;
      final catId = tx.categoryId ?? 'cat-lainnya-expense';
      categoryTotalsMap[catId] = (categoryTotalsMap[catId] ?? 0) + tx.amount;
    } else {
      totalIncome += tx.amount;
    }
  }

  final dailyTotals = <DailyTotal>[
    for (var i = 0; i < totalDaysInRange; i++)
      () {
        final d = addDays(range.start, i);
        return DailyTotal(date: d, expense: dailyExpenseMap[d] ?? 0);
      }(),
  ];

  final sortedCategories = categoryTotalsMap.entries
      .where((e) => e.value > 0)
      .map((e) => (categoryId: e.key, amount: e.value))
      .toList()
    ..sort((a, b) {
      final byAmt = b.amount.compareTo(a.amount);
      if (byAmt != 0) return byAmt;
      return a.categoryId.compareTo(b.categoryId);
    });

  final byCategory = _allocateLargestRemainderPercents(
    sortedCategories,
    totalExpense,
  );

  final effectiveStart =
      range.start.compareTo(openingDate) > 0 ? range.start : openingDate;
  final effectiveEnd = today.compareTo(range.end) < 0 ? today : range.end;
  final daysCounted = effectiveStart.compareTo(effectiveEnd) <= 0
      ? daysBetween(effectiveStart, effectiveEnd) + 1
      : 0;
  final avgPerDay = daysCounted > 0 ? totalExpense ~/ daysCounted : 0;

  return PeriodSummary(
    range: range,
    totalExpense: totalExpense,
    totalIncome: totalIncome,
    net: totalIncome - totalExpense,
    saved: saved,
    dailyTotals: dailyTotals,
    byCategory: byCategory,
    avgPerDay: avgPerDay,
    daysCounted: daysCounted,
    txCount: txCount,
  );
}

PeriodComparison comparePeriods(
  PeriodSummary current,
  PeriodSummary previous,
  String today,
) {
  final isOngoing =
      today.compareTo(current.range.start) >= 0 &&
      today.compareTo(current.range.end) <= 0;

  var currentTotal = current.totalExpense;
  var previousTotal = previous.totalExpense;

  if (isOngoing) {
    final elapsedDays = daysBetween(current.range.start, today) + 1;
    final curDays = math.min(elapsedDays, current.dailyTotals.length);
    final prevDays = math.min(elapsedDays, previous.dailyTotals.length);
    currentTotal = current.dailyTotals
        .take(curDays)
        .fold(0, (sum, d) => sum + d.expense);
    previousTotal = previous.dailyTotals
        .take(prevDays)
        .fold(0, (sum, d) => sum + d.expense);
  }

  final periodUnit = current.range.kind == PeriodKind.week ? 'minggu' : 'bulan';

  if (previousTotal == 0) {
    return PeriodComparison(
      previousTotal: 0,
      currentTotal: currentTotal,
      deltaPct: null,
      text: currentTotal > 0
          ? 'Belum ada catatan pengeluaran di $periodUnit lalu'
          : null,
    );
  }

  final rawPct = ((currentTotal - previousTotal) / previousTotal) * 100;
  final deltaPct = rawPct.round();

  if (rawPct.abs() < 5) {
    return PeriodComparison(
      previousTotal: previousTotal,
      currentTotal: currentTotal,
      deltaPct: deltaPct,
      text: 'Hampir sama dengan $periodUnit lalu',
    );
  }

  final direction = currentTotal > previousTotal ? 'Naik' : 'Turun';
  final absPct = deltaPct.abs();
  return PeriodComparison(
    previousTotal: previousTotal,
    currentTotal: currentTotal,
    deltaPct: deltaPct,
    text:
        '$direction $absPct% dari $periodUnit lalu (${formatHeroShort(currentTotal)} vs ${formatHeroShort(previousTotal)})',
  );
}
