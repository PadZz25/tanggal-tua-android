import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/goals.dart';
import 'package:tanggaltua/domain/models.dart';

GoalRecord _goal({
  String id = 'g-1',
  String name = 'Ganti SSD',
  int targetAmount = 100000,
  String startDate = '2026-11-01',
  String deadline = '2026-11-21',
  GoalStatus status = GoalStatus.active,
  int lastMilestone = 0,
  String createdAt = '2026-11-01T08:00:00Z',
}) {
  return GoalRecord(
    id: id,
    name: name,
    targetAmount: targetAmount,
    startDate: startDate,
    deadline: deadline,
    status: status,
    lastMilestone: lastMilestone,
    createdAt: createdAt,
  );
}

void main() {
  test('computeGoalMetrics computes progress, rounding, heavy flag, and track status', () {
    final g = _goal(
      targetAmount: 100000,
      startDate: '2026-11-01',
      deadline: '2026-11-21',
    );
    // Midpoint (10 of 20 days): expectedSaved = 50000
    final onTrack = computeGoalMetrics(
      goal: g,
      saved: 45000,
      today: '2026-11-11',
      currentDailyAllowance: 30000,
    );
    expect(onTrack.remaining, 55000);
    expect(onTrack.percent, 45);
    expect(onTrack.isAchieved, isFalse);
    expect(onTrack.isPastDeadline, isFalse);
    expect(onTrack.daysLeft, 10);
    expect(onTrack.weeksLeft, 2); // ceil(10 / 7)
    expect(onTrack.perWeek, 28000); // ceil(55000 / 2) = 27500 -> ceil 1000 = 28000
    expect(onTrack.monthsLeft, 1);
    expect(onTrack.perMonth, 55000);
    expect(onTrack.dailyEffect, 4000); // floor(28000 / 7) = 4000
    expect(onTrack.isHeavy, isFalse); // 28000 * 2 = 56000 <= 7 * 30000
    expect(onTrack.expectedSaved, 50000);
    expect(onTrack.trackStatus, GoalTrackStatus.onTrack); // 45000 * 10 == 50000 * 9

    final ahead = computeGoalMetrics(
      goal: g,
      saved: 55000,
      today: '2026-11-11',
      currentDailyAllowance: 30000,
    );
    expect(ahead.trackStatus, GoalTrackStatus.ahead); // 55000 * 10 == 50000 * 11

    final behind = computeGoalMetrics(
      goal: g,
      saved: 44000,
      today: '2026-11-11',
      currentDailyAllowance: 10000,
    );
    expect(behind.trackStatus, GoalTrackStatus.behind);
    // perWeek = 28000, 28000*2=56000 <= 70000 so test lower daily allowance
    final heavy = computeGoalMetrics(
      goal: g,
      saved: 0,
      today: '2026-11-11',
      currentDailyAllowance: 10000,
    );
    // remaining=100000, weeksLeft=2, perWeek=50000, 50000*2=100000 > 70000
    expect(heavy.isHeavy, isTrue);
  });

  test('computeGoalMetrics handles achieved, past deadline, and start day', () {
    final g = _goal(
      targetAmount: 100000,
      startDate: '2026-11-10',
      deadline: '2026-11-20',
    );
    final startEmpty = computeGoalMetrics(
      goal: g,
      saved: 0,
      today: '2026-11-10',
      currentDailyAllowance: 50000,
    );
    expect(startEmpty.expectedSaved, 0);
    expect(startEmpty.trackStatus, GoalTrackStatus.onTrack);

    final startSaved = computeGoalMetrics(
      goal: g,
      saved: 5000,
      today: '2026-11-10',
      currentDailyAllowance: 50000,
    );
    expect(startSaved.trackStatus, GoalTrackStatus.ahead);
    expect(startSaved.dailyEffect, 6000); // ceil(95000/2)=48000 -> 48000~/7=6857 -> floor 1000 = 6000

    final past = computeGoalMetrics(
      goal: g,
      saved: 40000,
      today: '2026-11-20',
      currentDailyAllowance: 50000,
    );
    expect(past.isPastDeadline, isTrue);
    expect(past.daysLeft, 0);
    expect(past.perWeek, isNull);
    expect(past.perMonth, isNull);

    final achieved = computeGoalMetrics(
      goal: g,
      saved: 120000,
      today: '2026-11-15',
      currentDailyAllowance: 50000,
    );
    expect(achieved.isAchieved, isTrue);
    expect(achieved.percent, 100);
    expect(achieved.remaining, -20000);
    expect(achieved.perWeek, isNull);
  });

  test('computeGoalMetrics small dailyEffect keeps exact rupiah under 1000', () {
    final g = _goal(
      targetAmount: 10000,
      startDate: '2026-11-01',
      deadline: '2026-12-01',
    );
    final m = computeGoalMetrics(
      goal: g,
      saved: 0,
      today: '2026-11-01',
      currentDailyAllowance: 50000,
    );
    // daysLeft=30, weeksLeft=5, perWeek=2000, dailyEffect=2000~/7=285 (<1000 exact)
    expect(m.perWeek, 2000);
    expect(m.dailyEffect, 285);
  });

  test('previewGoalDepositAllowance compares allowance before and after deposit', () {
    final preview = previewGoalDepositAllowance(
      currentBalance: 500000,
      spentToday: 20000,
      daysLeft: 10,
      depositAmount: 100000,
    );
    // startOfDay = 520000 -> 52000/day, remainingToday = 32000
    expect(preview.before.dailyAllowance, 52000);
    expect(preview.before.remainingToday, 32000);
    // after: currentBalance=400000, startOfDay=420000 -> 42000/day, remainingToday=22000
    expect(preview.after.dailyAllowance, 42000);
    expect(preview.after.remainingToday, 22000);
  });

  test('detectGoalMilestone and computeHighestMilestoneReached handle jumps', () {
    expect(
      detectGoalMilestone(saved: 24999, targetAmount: 100000, lastMilestone: 0),
      isNull,
    );
    expect(
      detectGoalMilestone(saved: 25000, targetAmount: 100000, lastMilestone: 0),
      25,
    );
    expect(
      detectGoalMilestone(saved: 80000, targetAmount: 100000, lastMilestone: 25),
      75,
    );
    expect(
      detectGoalMilestone(saved: 80000, targetAmount: 100000, lastMilestone: 75),
      isNull,
    );
    expect(
      computeHighestMilestoneReached(saved: 100000, targetAmount: 100000),
      100,
    );
    expect(
      computeHighestMilestoneReached(saved: 10000, targetAmount: 100000),
      0,
    );
  });

  test('validateGoalInput validates name, target bounds, and deadline', () {
    expect(
      validateGoalInput(
        name: '  ',
        targetAmount: 50000,
        deadline: '2026-12-01',
        today: '2026-11-22',
      ).ok,
      isFalse,
    );
    expect(
      validateGoalInput(
        name: 'a' * 41,
        targetAmount: 50000,
        deadline: '2026-12-01',
        today: '2026-11-22',
      ).ok,
      isFalse,
    );
    expect(
      validateGoalInput(
        name: 'Headset',
        targetAmount: 9999,
        deadline: '2026-12-01',
        today: '2026-11-22',
      ).ok,
      isFalse,
    );
    expect(
      validateGoalInput(
        name: 'Headset',
        targetAmount: 10000,
        deadline: '2026-11-22',
        today: '2026-11-22',
      ).ok,
      isFalse,
    );
    expect(
      validateGoalInput(
        name: 'Headset',
        targetAmount: 10000,
        deadline: '2026-11-23',
        today: '2026-11-22',
      ).ok,
      isTrue,
    );
  });

  test('sortActiveGoals and pickPrimaryActiveGoal order by deadline then createdAt', () {
    final gCompleted = _goal(
      id: 'g-done',
      deadline: '2026-11-23',
      status: GoalStatus.completed,
    );
    final gLate = _goal(
      id: 'g-late',
      deadline: '2026-12-30',
      createdAt: '2026-11-01T01:00:00Z',
    );
    final gSoon2 = _goal(
      id: 'g-soon-2',
      deadline: '2026-12-01',
      createdAt: '2026-11-01T09:00:00Z',
    );
    final gSoon1 = _goal(
      id: 'g-soon-1',
      deadline: '2026-12-01',
      createdAt: '2026-11-01T08:00:00Z',
    );

    final sorted = sortActiveGoals([gCompleted, gLate, gSoon2, gSoon1]);
    expect(sorted.map((g) => g.id).toList(), ['g-soon-1', 'g-soon-2', 'g-late']);
    expect(pickPrimaryActiveGoal([gCompleted, gLate, gSoon2, gSoon1])?.id, 'g-soon-1');
    expect(pickPrimaryActiveGoal([gCompleted]), isNull);
  });
}
