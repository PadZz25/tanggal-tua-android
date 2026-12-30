import 'dart:math' as math;

import 'dates.dart';
import 'models.dart';
import 'money.dart';
import 'savings.dart';
import 'summary.dart';

enum InsightRule { r1, r2, r3, r4 }

class InsightItem {
  const InsightItem({
    required this.id,
    required this.rule,
    required this.text,
    required this.explanation,
  });

  final String id;
  final InsightRule rule;
  final String text;
  final String explanation;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InsightItem &&
          id == other.id &&
          rule == other.rule &&
          text == other.text &&
          explanation == other.explanation;

  @override
  int get hashCode => Object.hash(id, rule, text, explanation);
}

Map<String, int> _sumExpensesByCategoryInWindow(
  Iterable<TransactionRecord> transactions,
  String start,
  String end,
  Set<String>? existingGoalIds,
) {
  final totals = <String, int>{};
  for (final tx in transactions) {
    if (tx.type != TransactionType.expense ||
        isLinkedGoalTransaction(tx, existingGoalIds)) {
      continue;
    }
    if (tx.date.compareTo(start) < 0 || tx.date.compareTo(end) > 0) continue;
    final catId = tx.categoryId ?? 'cat-lainnya-expense';
    totals[catId] = (totals[catId] ?? 0) + tx.amount;
  }
  return totals;
}

InsightItem? _buildR4Projection({
  required Iterable<TransactionRecord> transactions,
  required PeriodSummary currentSummary,
  required String today,
  required String openingDate,
  required int currentBalance,
  required int daysLeft,
  Set<String>? existingGoalIds,
}) {
  final range = currentSummary.range;
  final isOngoing =
      today.compareTo(range.start) >= 0 && today.compareTo(range.end) <= 0;
  if (!isOngoing || daysLeft <= 0) return null;

  final sevenDaysAgo = addDays(today, -6);
  final windowStart =
      sevenDaysAgo.compareTo(openingDate) > 0 ? sevenDaysAgo : openingDate;
  if (windowStart.compareTo(today) > 0) return null;

  var sum7 = 0;
  final activeDates = <String>{};

  for (final tx in transactions) {
    if (tx.type != TransactionType.expense ||
        isLinkedGoalTransaction(tx, existingGoalIds)) {
      continue;
    }
    if (tx.date.compareTo(windowStart) < 0 || tx.date.compareTo(today) > 0) {
      continue;
    }
    sum7 += tx.amount;
    if (tx.amount > 0) activeDates.add(tx.date);
  }

  if (activeDates.length < 3) return null;

  final daysCounted = daysBetween(windowStart, today) + 1;
  final avg = sum7 ~/ daysCounted;
  if (avg <= 0) return null;

  final safeBalance = math.max(currentBalance, 0);
  final daysCovered = safeBalance ~/ avg;

  final text = daysCovered >= daysLeft
      ? 'Dengan pengeluaran rata-rata ${formatHeroShort(avg)}/hari, uangmu cukup sampai kiriman ($daysLeft hari lagi).'
      : 'Dengan rata-rata ${formatHeroShort(avg)}/hari, uangmu cukup untuk $daysCovered hari, sedangkan kiriman $daysLeft hari lagi.';

  final explanation =
      'Total pengeluaran $daysCounted hari terakhir sebesar ${formatFull(sum7)} (rata-rata ${formatFull(avg)}/hari) dibandingkan sisa uangmu ${formatFull(safeBalance)} dengan jarak kiriman $daysLeft hari lagi.';

  return InsightItem(
    id: 'r4-$today',
    rule: InsightRule.r4,
    text: text,
    explanation: explanation,
  );
}

List<InsightItem> _buildR1CategoryChanges({
  required Iterable<TransactionRecord> transactions,
  required PeriodSummary currentSummary,
  required PeriodRange previousRange,
  required Map<String, String> categoryNames,
  required String today,
  Set<String>? existingGoalIds,
}) {
  final range = currentSummary.range;
  final isOngoing =
      today.compareTo(range.start) >= 0 && today.compareTo(range.end) <= 0;
  final periodUnit = range.kind == PeriodKind.week ? 'minggu' : 'bulan';
  final minThreshold = range.kind == PeriodKind.week ? 20000 : 50000;

  final currentWindowStart = range.start;
  final currentWindowEnd = isOngoing ? today : range.end;
  final elapsedDays = daysBetween(currentWindowStart, currentWindowEnd) + 1;

  final prevTotalDays = daysBetween(previousRange.start, previousRange.end) + 1;
  final prevWindowStart = previousRange.start;
  final prevWindowEnd = isOngoing
      ? addDays(previousRange.start, math.min(elapsedDays, prevTotalDays) - 1)
      : previousRange.end;

  final curByCat = _sumExpensesByCategoryInWindow(
    transactions,
    currentWindowStart,
    currentWindowEnd,
    existingGoalIds,
  );
  final prevByCat = _sumExpensesByCategoryInWindow(
    transactions,
    prevWindowStart,
    prevWindowEnd,
    existingGoalIds,
  );

  final candidates = <({
    String catId,
    String catName,
    int curAmount,
    int prevAmount,
    int absDiff,
    int pct,
  })>[];

  for (final entry in prevByCat.entries) {
    final prevAmount = entry.value;
    if (prevAmount <= 0) continue;
    final curAmount = curByCat[entry.key] ?? 0;
    if (math.max(curAmount, prevAmount) < minThreshold) continue;

    final absDiff = (curAmount - prevAmount).abs();
    if (absDiff * 5 < prevAmount) continue; // < 20%

    final catName = categoryNames[entry.key] ?? 'Lainnya';
    final pct = ((absDiff / prevAmount) * 100).round();
    candidates.add((
      catId: entry.key,
      catName: catName,
      curAmount: curAmount,
      prevAmount: prevAmount,
      absDiff: absDiff,
      pct: pct,
    ));
  }

  candidates.sort((a, b) {
    final byDiff = b.absDiff.compareTo(a.absDiff);
    if (byDiff != 0) return byDiff;
    final byCur = b.curAmount.compareTo(a.curAmount);
    if (byCur != 0) return byCur;
    return a.catName.toLowerCase().compareTo(b.catName.toLowerCase());
  });

  final curRangeDesc = formatDateRangeLabel(currentWindowStart, currentWindowEnd);
  final prevRangeDesc = formatDateRangeLabel(prevWindowStart, prevWindowEnd);

  return candidates.take(2).map((item) {
    final dir = item.curAmount > item.prevAmount ? 'naik' : 'turun';
    return InsightItem(
      id: 'r1-${item.catId}',
      rule: InsightRule.r1,
      text:
          '${item.catName} $periodUnit ini $dir ${item.pct}% dari $periodUnit lalu (${formatHeroShort(item.curAmount)} vs ${formatHeroShort(item.prevAmount)})',
      explanation:
          'Pengeluaran ${item.catName} pada $curRangeDesc sebesar ${formatFull(item.curAmount)} dibandingkan $prevRangeDesc sebesar ${formatFull(item.prevAmount)} ($dir ${formatFull(item.absDiff)}, atau ${item.pct}%).',
    );
  }).toList();
}

InsightItem? _buildR2TopCategory({
  required PeriodSummary currentSummary,
  required Map<String, String> categoryNames,
}) {
  if (currentSummary.totalExpense <= 0 || currentSummary.byCategory.isEmpty) {
    return null;
  }

  final periodUnit =
      currentSummary.range.kind == PeriodKind.week ? 'minggu' : 'bulan';
  final sorted = currentSummary.byCategory
      .map((item) => (item: item, name: categoryNames[item.categoryId] ?? 'Lainnya'))
      .toList()
    ..sort((a, b) {
      final byAmt = b.item.amount.compareTo(a.item.amount);
      if (byAmt != 0) return byAmt;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  final top = sorted.first;
  if (top.item.amount * 10 < currentSummary.totalExpense * 3) return null;

  return InsightItem(
    id: 'r2-${top.item.categoryId}',
    rule: InsightRule.r2,
    text:
        '${top.name} jadi pengeluaran terbesar $periodUnit ini: ${top.item.percent}% (${formatHeroShort(top.item.amount)}).',
    explanation:
        'Dari total pengeluaran ${formatFull(currentSummary.totalExpense)} pada $periodUnit ini, ${top.name} mencatat ${formatFull(top.item.amount)} (${top.item.percent}%).',
  );
}

InsightItem? _buildR3ZeroSpendDays({
  required PeriodSummary currentSummary,
  required String today,
  required String openingDate,
}) {
  final range = currentSummary.range;
  final effectiveStart =
      range.start.compareTo(openingDate) > 0 ? range.start : openingDate;
  final effectiveEnd = today.compareTo(range.end) < 0 ? today : range.end;
  if (effectiveStart.compareTo(effectiveEnd) > 0) return null;

  final elapsedDays = daysBetween(effectiveStart, effectiveEnd) + 1;
  if (elapsedDays < 2) return null;

  final zeroDays = currentSummary.dailyTotals
      .where(
        (d) =>
            d.date.compareTo(effectiveStart) >= 0 &&
            d.date.compareTo(effectiveEnd) <= 0 &&
            d.expense == 0,
      )
      .length;
  if (zeroDays < 1) return null;

  final periodUnit = range.kind == PeriodKind.week ? 'minggu' : 'bulan';
  final rangeLabel = formatDateRangeLabel(effectiveStart, effectiveEnd);

  return InsightItem(
    id: 'r3-${range.start}',
    rule: InsightRule.r3,
    text: 'Ada $zeroDays hari tanpa pengeluaran $periodUnit ini.',
    explanation:
        'Dari $elapsedDays hari yang sudah berjalan ($rangeLabel), tercatat $zeroDays hari tanpa pengeluaran sama sekali dengan total keluar ${formatFull(currentSummary.totalExpense)}.',
  );
}

List<InsightItem> generateInsights({
  required Iterable<TransactionRecord> transactions,
  required PeriodSummary currentSummary,
  required PeriodRange previousRange,
  required Map<String, String> categoryNames,
  required String today,
  required String openingDate,
  required int currentBalance,
  required int daysLeft,
  Set<String>? existingGoalIds,
}) {
  final items = <InsightItem>[];

  final r4 = _buildR4Projection(
    transactions: transactions,
    currentSummary: currentSummary,
    today: today,
    openingDate: openingDate,
    currentBalance: currentBalance,
    daysLeft: daysLeft,
    existingGoalIds: existingGoalIds,
  );
  if (r4 != null) items.add(r4);

  items.addAll(
    _buildR1CategoryChanges(
      transactions: transactions,
      currentSummary: currentSummary,
      previousRange: previousRange,
      categoryNames: categoryNames,
      today: today,
      existingGoalIds: existingGoalIds,
    ),
  );

  final r2 = _buildR2TopCategory(
    currentSummary: currentSummary,
    categoryNames: categoryNames,
  );
  if (r2 != null) items.add(r2);

  final r3 = _buildR3ZeroSpendDays(
    currentSummary: currentSummary,
    today: today,
    openingDate: openingDate,
  );
  if (r3 != null) items.add(r3);

  return items.take(3).toList();
}
