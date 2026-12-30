import 'dates.dart';
import 'models.dart';
import 'savings.dart';

const int defaultTanggalTuaThreshold = 30000;

({int currentBalance, int spentToday}) computeBalances({
  required int openingBalance,
  required String openingDate,
  required String today,
  required Iterable<TransactionRecord> transactions,
  Set<String>? existingGoalIds,
}) {
  var currentBalance = openingBalance;
  var spentToday = 0;

  for (final tx in transactions) {
    if (tx.date.compareTo(openingDate) >= 0) {
      switch (tx.type) {
        case TransactionType.income:
        case TransactionType.adjustment:
          currentBalance += tx.amount;
        case TransactionType.expense:
          currentBalance -= tx.amount;
      }
    }

    // Active goal transfers lower balance evenly across remaining days; orphan goalIds count as spentToday.
    if (tx.date == today &&
        tx.type == TransactionType.expense &&
        !isLinkedGoalTransaction(tx, existingGoalIds)) {
      spentToday += tx.amount;
    }
  }

  return (currentBalance: currentBalance, spentToday: spentToday);
}

AllowanceCalculation computeAllowance({
  required int currentBalance,
  required int spentToday,
  required int daysLeft,
}) {
  final startOfDayBalance = currentBalance + spentToday;
  if (daysLeft <= 0 || startOfDayBalance <= 0) {
    return AllowanceCalculation(
      dailyAllowance: 0,
      remainingToday: -spentToday,
      usedRatio: 1,
    );
  }

  final dailyAllowance = startOfDayBalance ~/ daysLeft;
  final remainingToday = dailyAllowance - spentToday;
  final usedRatio = dailyAllowance == 0
      ? 1.0
      : (spentToday / dailyAllowance).clamp(0.0, 1.0);

  return AllowanceCalculation(
    dailyAllowance: dailyAllowance,
    remainingToday: remainingToday,
    usedRatio: usedRatio,
  );
}

MascotMood getMascotMood(HomeStateKind state) {
  switch (state) {
    case HomeStateKind.normal:
    case HomeStateKind.fresh:
    case HomeStateKind.paydayNeeded:
      return MascotMood.smile;
    case HomeStateKind.tanggalTua:
      return MascotMood.flat;
    case HomeStateKind.over:
      return MascotMood.oops;
    case HomeStateKind.broke:
      return MascotMood.sleepy;
  }
}

HomeStateResult getHomeState({
  required String today,
  required String nextPayday,
  required int currentBalance,
  required int spentToday,
  int tanggalTuaThreshold = defaultTanggalTuaThreshold,
}) {
  final daysLeft = daysBetween(today, nextPayday);
  final startOfDayBalance = currentBalance + spentToday;

  if (daysLeft <= 0) {
    return HomeStateResult(
      state: HomeStateKind.paydayNeeded,
      mood: MascotMood.smile,
      daysLeft: 0,
      currentBalance: currentBalance,
      spentToday: spentToday,
      dailyAllowance: 0,
      remainingToday: 0,
      usedRatio: 0,
    );
  }

  if (startOfDayBalance <= 0) {
    return HomeStateResult(
      state: HomeStateKind.broke,
      mood: MascotMood.sleepy,
      daysLeft: daysLeft,
      currentBalance: currentBalance,
      spentToday: spentToday,
      dailyAllowance: 0,
      remainingToday: 0,
      usedRatio: 1,
    );
  }

  final allowance = computeAllowance(
    currentBalance: currentBalance,
    spentToday: spentToday,
    daysLeft: daysLeft,
  );

  final HomeStateKind state;
  if (allowance.remainingToday < 0) {
    state = HomeStateKind.over;
  } else if (allowance.dailyAllowance < tanggalTuaThreshold ||
      allowance.remainingToday <= 0.2 * allowance.dailyAllowance) {
    state = HomeStateKind.tanggalTua;
  } else if (spentToday == 0) {
    state = HomeStateKind.fresh;
  } else {
    state = HomeStateKind.normal;
  }

  return HomeStateResult(
    state: state,
    mood: getMascotMood(state),
    daysLeft: daysLeft,
    currentBalance: currentBalance,
    spentToday: spentToday,
    dailyAllowance: allowance.dailyAllowance,
    remainingToday: allowance.remainingToday,
    usedRatio: allowance.usedRatio,
  );
}
