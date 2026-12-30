import 'dart:math' as math;

import 'allowance.dart';
import 'dates.dart';
import 'models.dart';
import 'savings.dart';

const int minGoalTarget = 10000;
const int maxGoalTarget = 1000000000;
const int maxActiveGoals = 3;
const List<int> goalMilestones = [25, 50, 75, 100];

enum GoalTrackStatus {
  ahead('Lebih cepat'),
  onTrack('Di jalur'),
  behind('Sedikit tertinggal');

  const GoalTrackStatus(this.label);

  final String label;
}

class GoalMetrics {
  const GoalMetrics({
    required this.saved,
    required this.remaining,
    required this.percent,
    required this.isAchieved,
    required this.daysLeft,
    required this.isPastDeadline,
    this.weeksLeft,
    this.monthsLeft,
    this.perWeek,
    this.perMonth,
    this.dailyEffect,
    required this.isHeavy,
    required this.expectedSaved,
    required this.trackStatus,
  });

  final int saved;
  final int remaining;
  final int percent;
  final bool isAchieved;
  final int daysLeft;
  final bool isPastDeadline;
  final int? weeksLeft;
  final int? monthsLeft;
  final int? perWeek;
  final int? perMonth;
  final int? dailyEffect;
  final bool isHeavy;
  final int expectedSaved;
  final GoalTrackStatus trackStatus;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GoalMetrics &&
          saved == other.saved &&
          remaining == other.remaining &&
          percent == other.percent &&
          isAchieved == other.isAchieved &&
          daysLeft == other.daysLeft &&
          isPastDeadline == other.isPastDeadline &&
          weeksLeft == other.weeksLeft &&
          monthsLeft == other.monthsLeft &&
          perWeek == other.perWeek &&
          perMonth == other.perMonth &&
          dailyEffect == other.dailyEffect &&
          isHeavy == other.isHeavy &&
          expectedSaved == other.expectedSaved &&
          trackStatus == other.trackStatus;

  @override
  int get hashCode => Object.hash(
    saved,
    remaining,
    percent,
    isAchieved,
    daysLeft,
    isPastDeadline,
    weeksLeft,
    monthsLeft,
    perWeek,
    perMonth,
    dailyEffect,
    isHeavy,
    expectedSaved,
    trackStatus,
  );
}

GoalMetrics computeGoalMetrics({
  required GoalRecord goal,
  required int saved,
  required String today,
  required int currentDailyAllowance,
}) {
  final remaining = goal.targetAmount - saved;
  final percent = ((saved * 100) ~/ goal.targetAmount).clamp(0, 100);
  final isAchieved = saved >= goal.targetAmount;

  final rawDaysLeft = daysBetween(today, goal.deadline);
  final isPastDeadline = rawDaysLeft <= 0;
  final daysLeft = isPastDeadline ? 0 : rawDaysLeft;

  int? weeksLeft;
  int? monthsLeft;
  int? perWeek;
  int? perMonth;
  int? dailyEffect;
  var isHeavy = false;

  if (remaining > 0 && !isPastDeadline) {
    weeksLeft = math.max(1, (daysLeft + 6) ~/ 7);
    final rawPerWeek = (remaining + weeksLeft - 1) ~/ weeksLeft;
    perWeek = ((rawPerWeek + 999) ~/ 1000) * 1000;

    monthsLeft = math.max(1, (daysLeft + 29) ~/ 30);
    final rawPerMonth = (remaining + monthsLeft - 1) ~/ monthsLeft;
    perMonth = ((rawPerMonth + 999) ~/ 1000) * 1000;

    final rawDaily = perWeek ~/ 7;
    dailyEffect = rawDaily >= 1000 ? (rawDaily ~/ 1000) * 1000 : rawDaily;
    isHeavy =
        currentDailyAllowance > 0 && perWeek * 2 > 7 * currentDailyAllowance;
  }

  final totalDays = math.max(1, daysBetween(goal.startDate, goal.deadline));
  final elapsedDays = daysBetween(goal.startDate, today).clamp(0, totalDays);
  final expectedSaved = (goal.targetAmount * elapsedDays) ~/ totalDays;

  final GoalTrackStatus trackStatus;
  if (expectedSaved == 0) {
    trackStatus = saved > 0 ? GoalTrackStatus.ahead : GoalTrackStatus.onTrack;
  } else if (saved * 10 >= expectedSaved * 11) {
    trackStatus = GoalTrackStatus.ahead;
  } else if (saved * 10 >= expectedSaved * 9) {
    trackStatus = GoalTrackStatus.onTrack;
  } else {
    trackStatus = GoalTrackStatus.behind;
  }

  return GoalMetrics(
    saved: saved,
    remaining: remaining,
    percent: percent,
    isAchieved: isAchieved,
    daysLeft: daysLeft,
    isPastDeadline: isPastDeadline,
    weeksLeft: weeksLeft,
    monthsLeft: monthsLeft,
    perWeek: perWeek,
    perMonth: perMonth,
    dailyEffect: dailyEffect,
    isHeavy: isHeavy,
    expectedSaved: expectedSaved,
    trackStatus: trackStatus,
  );
}

({AllowanceCalculation before, AllowanceCalculation after})
previewGoalDepositAllowance({
  required int currentBalance,
  required int spentToday,
  required int daysLeft,
  required int depositAmount,
}) {
  final before = computeAllowance(
    currentBalance: currentBalance,
    spentToday: spentToday,
    daysLeft: daysLeft,
  );
  final after = computeAllowance(
    currentBalance: currentBalance - math.max(0, depositAmount),
    spentToday: spentToday,
    daysLeft: daysLeft,
  );
  return (before: before, after: after);
}

int? detectGoalMilestone({
  required int saved,
  required int targetAmount,
  required int lastMilestone,
}) {
  if (targetAmount <= 0) return null;
  int? reached;
  for (final m in goalMilestones) {
    if (m > lastMilestone && saved * 100 >= targetAmount * m) {
      reached = m;
    }
  }
  return reached;
}

int computeHighestMilestoneReached({
  required int saved,
  required int targetAmount,
}) {
  if (targetAmount <= 0) return 0;
  var highest = 0;
  for (final m in goalMilestones) {
    if (saved * 100 >= targetAmount * m) {
      highest = m;
    }
  }
  return highest;
}

GoalTxValidation validateGoalInput({
  required String name,
  required int? targetAmount,
  required String deadline,
  required String today,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return const GoalTxValidation(
      ok: false,
      error: 'Nama target wajib diisi.',
    );
  }
  if (trimmed.length > 40) {
    return const GoalTxValidation(
      ok: false,
      error: 'Nama target maksimal 40 karakter.',
    );
  }
  if (targetAmount == null ||
      targetAmount < minGoalTarget ||
      targetAmount > maxGoalTarget) {
    return const GoalTxValidation(
      ok: false,
      error: 'Target antara Rp 10.000 sampai Rp 1.000.000.000.',
    );
  }
  if (daysBetween(today, deadline) < 1) {
    return const GoalTxValidation(
      ok: false,
      error: 'Tenggat harus minimal besok.',
    );
  }
  return const GoalTxValidation(ok: true);
}

List<GoalRecord> sortActiveGoals(Iterable<GoalRecord> goals) {
  final active = goals.where((g) => g.status == GoalStatus.active).toList();
  active.sort((a, b) {
    final byDeadline = a.deadline.compareTo(b.deadline);
    if (byDeadline != 0) return byDeadline;
    return a.createdAt.compareTo(b.createdAt);
  });
  return active;
}

GoalRecord? pickPrimaryActiveGoal(Iterable<GoalRecord> goals) {
  final active = sortActiveGoals(goals);
  return active.isEmpty ? null : active.first;
}
