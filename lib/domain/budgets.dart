import 'dart:math' as math;

import 'dates.dart';
import 'models.dart';
import 'money.dart';
import 'savings.dart';
import 'summary.dart';

const int minBudgetAmount = 1000;
const int maxBudgetAmount = 1000000000;

enum BudgetStatus { aman, hampir, habis }

enum BudgetCrossing { hampir, habis }

class BudgetEvaluation {
  const BudgetEvaluation({
    required this.budget,
    required this.range,
    required this.spent,
    required this.remaining,
    required this.ratio,
    required this.status,
    required this.daysLeftInPeriod,
    required this.perHari,
    required this.perHariText,
    required this.statusText,
  });

  final BudgetRecord budget;
  final PeriodRange range;
  final int spent;
  final int remaining;
  final double ratio;
  final BudgetStatus status;
  final int daysLeftInPeriod;
  final int perHari;
  final String? perHariText;
  final String statusText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BudgetEvaluation &&
          budget == other.budget &&
          range == other.range &&
          spent == other.spent &&
          remaining == other.remaining &&
          ratio == other.ratio &&
          status == other.status &&
          daysLeftInPeriod == other.daysLeftInPeriod &&
          perHari == other.perHari &&
          perHariText == other.perHariText &&
          statusText == other.statusText;

  @override
  int get hashCode => Object.hash(
    budget,
    range,
    spent,
    remaining,
    ratio,
    status,
    daysLeftInPeriod,
    perHari,
    perHariText,
    statusText,
  );
}

({String start, String end}) getBudgetWindowRange(String today) {
  final week = getPeriodRange(PeriodKind.week, today);
  final month = getPeriodRange(PeriodKind.month, today);
  return (
    start: week.start.compareTo(month.start) < 0 ? week.start : month.start,
    end: week.end.compareTo(month.end) > 0 ? week.end : month.end,
  );
}

BudgetCrossing? detectCrossing(int spentBefore, int spentAfter, int amount) {
  if (amount <= 0 || spentAfter <= spentBefore) return null;
  final wasHabis = spentBefore >= amount;
  final nowHabis = spentAfter >= amount;
  if (!wasHabis && nowHabis) {
    return BudgetCrossing.habis;
  }

  final wasHampir = spentBefore * 5 >= amount * 4;
  final nowHampir = spentAfter * 5 >= amount * 4;
  if (!wasHampir && nowHampir) {
    return BudgetCrossing.hampir;
  }

  return null;
}

BudgetEvaluation evaluateBudget({
  required BudgetRecord budget,
  required Iterable<TransactionRecord> transactions,
  required String today,
  Set<String>? existingGoalIds,
}) {
  final periodKind = budget.period == BudgetPeriod.week
      ? PeriodKind.week
      : PeriodKind.month;
  final range = getPeriodRange(periodKind, today);
  var spent = 0;

  for (final tx in transactions) {
    if (tx.type != TransactionType.expense) continue;
    // Matches Beranda/Riwayat/Ringkasan: orphan goalIds count as regular expenses.
    if (isLinkedGoalTransaction(tx, existingGoalIds)) continue;
    if (tx.categoryId != budget.categoryId) continue;
    if (tx.date.compareTo(range.start) < 0 ||
        tx.date.compareTo(range.end) > 0) {
      continue;
    }
    spent += tx.amount;
  }

  final remaining = budget.amount - spent;
  final ratio = budget.amount > 0 ? spent / budget.amount : 0.0;

  final BudgetStatus status;
  if (spent >= budget.amount) {
    status = BudgetStatus.habis;
  } else if (spent * 5 >= budget.amount * 4) {
    status = BudgetStatus.hampir;
  } else {
    status = BudgetStatus.aman;
  }

  final daysLeftInPeriod = math.max(1, daysBetween(today, range.end) + 1);
  final perHari = remaining > 0
      ? ((remaining ~/ daysLeftInPeriod) ~/ 1000) * 1000
      : 0;
  final perHariText = remaining > 0 && perHari > 0
      ? 'sekitar ${formatHeroShort(perHari)} per hari'
      : null;

  final String statusText;
  if (status == BudgetStatus.aman) {
    statusText =
        'Sisa ${formatHeroShort(remaining)} dari ${formatHeroShort(budget.amount)}';
  } else if (status == BudgetStatus.hampir) {
    statusText = 'Hampir habis: sisa ${formatHeroShort(remaining)}';
  } else if (remaining == 0) {
    statusText = 'Anggaran habis';
  } else {
    statusText = 'Lewat ${formatHeroShort(remaining.abs())} dari anggaran';
  }

  return BudgetEvaluation(
    budget: budget,
    range: range,
    spent: spent,
    remaining: remaining,
    ratio: ratio,
    status: status,
    daysLeftInPeriod: daysLeftInPeriod,
    perHari: perHari,
    perHariText: perHariText,
    statusText: statusText,
  );
}

List<BudgetEvaluation> evaluateAllBudgets({
  required Iterable<BudgetRecord> budgets,
  required Iterable<TransactionRecord> transactions,
  required String today,
  Set<String>? existingGoalIds,
}) {
  final list = budgets
      .map(
        (b) => evaluateBudget(
          budget: b,
          transactions: transactions,
          today: today,
          existingGoalIds: existingGoalIds,
        ),
      )
      .toList();
  list.sort((a, b) {
    final byRatio = b.ratio.compareTo(a.ratio);
    if (byRatio != 0) return byRatio;
    final bySpent = b.spent.compareTo(a.spent);
    if (bySpent != 0) return bySpent;
    return a.budget.categoryId.compareTo(b.budget.categoryId);
  });
  return list;
}

String formatBudgetCrossingToast({
  required BudgetCrossing crossing,
  required String categoryName,
  required int remaining,
}) {
  if (crossing == BudgetCrossing.hampir) {
    return 'Anggaran $categoryName tinggal ${formatHeroShort(math.max(0, remaining))}.';
  }
  if (remaining < 0) {
    return 'Anggaran $categoryName sudah lewat ${formatHeroShort(remaining.abs())}. Tidak apa-apa, kita pantau.';
  }
  return 'Anggaran $categoryName sudah habis. Tidak apa-apa, kita pantau.';
}

String? evaluateBudgetCrossingForNewTx({
  required Iterable<BudgetRecord> budgets,
  required Iterable<TransactionRecord> transactionsBefore,
  required TransactionRecord createdTx,
  required Map<String, String> categoryNames,
  required String today,
  Set<String>? existingGoalIds,
}) {
  if (createdTx.type != TransactionType.expense ||
      isLinkedGoalTransaction(createdTx, existingGoalIds) ||
      createdTx.categoryId == null) {
    return null;
  }

  BudgetRecord? budget;
  for (final b in budgets) {
    if (b.categoryId == createdTx.categoryId) {
      budget = b;
      break;
    }
  }
  if (budget == null) return null;

  final beforeEval = evaluateBudget(
    budget: budget,
    transactions: transactionsBefore,
    today: today,
    existingGoalIds: existingGoalIds,
  );
  if (createdTx.date.compareTo(beforeEval.range.start) < 0 ||
      createdTx.date.compareTo(beforeEval.range.end) > 0) {
    return null;
  }

  final spentAfter = beforeEval.spent + createdTx.amount;
  final crossing = detectCrossing(beforeEval.spent, spentAfter, budget.amount);
  if (crossing == null) return null;

  final categoryName = categoryNames[budget.categoryId] ?? 'Kategori';
  return formatBudgetCrossingToast(
    crossing: crossing,
    categoryName: categoryName,
    remaining: budget.amount - spentAfter,
  );
}

String? formatBudgetHomeAlert({
  required Iterable<BudgetEvaluation> evaluations,
  required Map<String, String> categoryNames,
}) {
  final alerts = evaluations
      .where(
        (e) =>
            e.status == BudgetStatus.hampir || e.status == BudgetStatus.habis,
      )
      .take(2)
      .toList();
  if (alerts.isEmpty) return null;

  return alerts
      .map((e) {
        final catName = categoryNames[e.budget.categoryId] ?? 'Kategori';
        if (e.status == BudgetStatus.hampir) {
          return '$catName hampir habis';
        }
        if (e.remaining < 0) {
          return '$catName lewat ${formatHeroShort(e.remaining.abs())}';
        }
        return '$catName habis';
      })
      .join(' · ');
}
