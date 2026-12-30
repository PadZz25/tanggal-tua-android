import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/repositories.dart';
import '../../domain/budgets.dart';
import '../../domain/models.dart';
import '../../domain/streak.dart';

Set<String> _mergeLoggedDates(
  Set<String> txDates,
  Iterable<DayMarkRecord> dayMarks, {
  String? excludeMarkDate,
  String? addDate,
}) {
  final merged = <String>{...txDates};
  for (final mark in dayMarks) {
    if (mark.kind == 'no_spend' && mark.date != excludeMarkDate) {
      merged.add(mark.date);
    }
  }
  if (addDate != null) {
    merged.add(addDate);
  }
  return merged;
}

Future<({
  List<BudgetRecord> budgets,
  List<TransactionRecord> expensesBefore,
  Set<String> existingGoalIds,
})> captureBudgetSnapshotBeforeSave({
  required TanggalTuaRepository repo,
  required String today,
  List<BudgetRecord>? cachedBudgets,
  Set<String>? cachedGoalIds,
}) async {
  final budgets = cachedBudgets ?? await repo.getAllBudgets();
  if (budgets.isEmpty) {
    return (
      budgets: const <BudgetRecord>[],
      expensesBefore: const <TransactionRecord>[],
      existingGoalIds: cachedGoalIds ?? const <String>{},
    );
  }
  final window = getBudgetWindowRange(today);
  final expensesBefore = await repo.getBudgetWindowExpenses(
    window.start,
    window.end,
  );
  final existingGoalIds =
      cachedGoalIds ?? (await repo.getAllGoals()).map((g) => g.id).toSet();
  return (
    budgets: budgets,
    expensesBefore: expensesBefore,
    existingGoalIds: existingGoalIds,
  );
}

Future<void> runNewTransactionEffects({
  required TanggalTuaRepository repo,
  required ToastNotifier toastNotifier,
  required MascotReactionNotifier mascotReaction,
  required MascotCelebrationNotifier mascotCelebration,
  required TransactionRecord createdTx,
  required Set<String> loggedTxDatesBefore,
  required List<DayMarkRecord> dayMarksBefore,
  required int lastCelebratedStreak,
  required String today,
  required String baseMessage,
  required Future<void> Function() undoTx,
  List<BudgetRecord> budgets = const [],
  List<TransactionRecord> budgetExpensesBefore = const [],
  Map<String, String> categoryNames = const {},
  Set<String>? existingGoalIds,
}) async {
  // Decision 2 (Opsi A): an expense replaces any no_spend mark on the same day.
  DayMarkRecord? removedMark;
  if (createdTx.type == TransactionType.expense &&
      dayMarksBefore.any(
        (m) => m.date == createdTx.date && m.kind == 'no_spend',
      )) {
    removedMark = await repo.removeDayMark(createdTx.date);
  }

  final prevDates = _mergeLoggedDates(loggedTxDatesBefore, dayMarksBefore);
  final prevStreak = computeStreakFromDates(
    loggedDates: prevDates,
    today: today,
  );

  final countsForStreak =
      createdTx.type == TransactionType.expense ||
      createdTx.type == TransactionType.income;
  final nextDates = _mergeLoggedDates(
    loggedTxDatesBefore,
    dayMarksBefore,
    excludeMarkDate: removedMark?.date,
    addDate: countsForStreak ? createdTx.date : null,
  );
  final nextStreak = computeStreakFromDates(
    loggedDates: nextDates,
    today: today,
  );

  final milestone = resolveStreakMilestone(
    prevStreak: prevStreak.currentStreak,
    nextStreak: nextStreak.currentStreak,
    lastCelebratedStreak: lastCelebratedStreak,
  );

  final budgetCrossingMsg = evaluateBudgetCrossingForNewTx(
    budgets: budgets,
    transactionsBefore: budgetExpensesBefore,
    createdTx: createdTx,
    categoryNames: categoryNames,
    today: today,
    existingGoalIds: existingGoalIds,
  );

  final parts = <String>[baseMessage];
  final milestoneReached = milestone.milestoneReached;
  if (milestoneReached != null) {
    final copy = getMilestoneCelebrationCopy(milestoneReached);
    await repo.updateSettings(
      SettingsEntriesCompanion(
        lastCelebratedStreak: Value(milestone.nextLastCelebratedStreak),
      ),
    );
    mascotCelebration.show(
      MascotCelebration(
        mood: MascotMood.cheer,
        message: copy.heroMessage,
        date: today,
      ),
    );
    parts.add(copy.toastMessage);
  } else {
    // Decision 3a (Opsi A): the next transaction clears a prior celebration.
    mascotCelebration.clear();
    if (!prevStreak.isLoggedToday && nextStreak.isLoggedToday) {
      parts.add(getFirstLogTodayCopy(today, nextStreak.currentStreak));
    }
  }

  if (budgetCrossingMsg != null) {
    parts.add(budgetCrossingMsg);
  }

  HapticFeedback.lightImpact();
  if (milestoneReached != null) {
    mascotReaction.triggerMilestone();
  } else {
    mascotReaction.trigger();
  }

  toastNotifier.show(
    message: parts.join(' · '),
    onUndo: () async {
      await undoTx();
      if (removedMark != null) {
        await repo.restoreDayMark(removedMark);
      }
      if (milestoneReached != null) {
        await repo.updateSettings(
          SettingsEntriesCompanion(
            lastCelebratedStreak: Value(lastCelebratedStreak),
          ),
        );
        mascotCelebration.clear();
      }
    },
  );
}

Future<void> markNoSpendTodayWithEffects({
  required TanggalTuaRepository repo,
  required ToastNotifier toastNotifier,
  required MascotReactionNotifier mascotReaction,
  required MascotCelebrationNotifier mascotCelebration,
  required Set<String> loggedTxDatesBefore,
  required List<DayMarkRecord> dayMarksBefore,
  required int lastCelebratedStreak,
  required String today,
}) async {
  final prevDates = _mergeLoggedDates(loggedTxDatesBefore, dayMarksBefore);
  final prevStreak = computeStreakFromDates(
    loggedDates: prevDates,
    today: today,
  );
  if (prevStreak.isLoggedToday) return;

  final entry = await repo.markNoSpendDay(today);
  final nextDates = _mergeLoggedDates(
    loggedTxDatesBefore,
    dayMarksBefore,
    addDate: entry.date,
  );
  final nextStreak = computeStreakFromDates(
    loggedDates: nextDates,
    today: today,
  );

  final milestone = resolveStreakMilestone(
    prevStreak: prevStreak.currentStreak,
    nextStreak: nextStreak.currentStreak,
    lastCelebratedStreak: lastCelebratedStreak,
  );

  final parts = <String>['Tersimpan · Hari ini tanpa pengeluaran'];
  final milestoneReached = milestone.milestoneReached;
  if (milestoneReached != null) {
    final copy = getMilestoneCelebrationCopy(milestoneReached);
    await repo.updateSettings(
      SettingsEntriesCompanion(
        lastCelebratedStreak: Value(milestone.nextLastCelebratedStreak),
      ),
    );
    mascotCelebration.show(
      MascotCelebration(
        mood: MascotMood.cheer,
        message: copy.heroMessage,
        date: today,
      ),
    );
    parts.add(copy.toastMessage);
  } else {
    mascotCelebration.clear();
    parts.add(getFirstLogTodayCopy(today, nextStreak.currentStreak));
  }

  HapticFeedback.lightImpact();
  if (milestoneReached != null) {
    mascotReaction.triggerMilestone();
  } else {
    mascotReaction.trigger();
  }

  toastNotifier.show(
    message: parts.join(' · '),
    onUndo: () async {
      await repo.removeDayMark(today);
      if (milestoneReached != null) {
        await repo.updateSettings(
          SettingsEntriesCompanion(
            lastCelebratedStreak: Value(lastCelebratedStreak),
          ),
        );
        mascotCelebration.clear();
      }
    },
  );
}
