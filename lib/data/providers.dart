import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/allowance.dart';
import '../domain/banners.dart';
import '../domain/budgets.dart';
import '../domain/copy.dart';
import '../domain/dates.dart';
import '../domain/goals.dart';
import '../domain/insights.dart';
import '../domain/models.dart';
import '../domain/parser/keywords.dart';
import '../domain/reminder.dart';
import '../domain/savings.dart';
import '../domain/streak.dart';
import '../domain/summary.dart';
import '../services/android_platform_service.dart';
import '../services/backup_export_service.dart';
import '../services/reminder_notification_service.dart';
import 'database.dart';
import 'repositories.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<TanggalTuaRepository>((ref) {
  return TanggalTuaRepository(ref.watch(databaseProvider));
});

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final androidPlatformServiceProvider = Provider<AndroidPlatformService>(
  (ref) => MethodChannelAndroidPlatformService(),
);

final reminderNotificationClientProvider =
    Provider<ReminderNotificationClient>(
      (ref) => FlutterLocalReminderClient(
        ref.watch(androidPlatformServiceProvider),
      ),
    );

final reminderSyncCoordinatorProvider = Provider<ReminderSyncCoordinator>(
  (ref) => ReminderSyncCoordinator(
    ref.watch(reminderNotificationClientProvider),
  ),
);

final shareFilesProvider = Provider<ShareFilesCallback>(
  (ref) => SharePlus.instance.share,
);

final jsonBackupExporterProvider = Provider<JsonBackupExporter>(
  (ref) => exportAndShareJsonBackup,
);

final quickAddFocusTickProvider =
    NotifierProvider<QuickAddFocusTickNotifier, int>(
      QuickAddFocusTickNotifier.new,
    );

class QuickAddFocusTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void requestFocus() => state += 1;
}

final currentMinutesProvider = NotifierProvider<CurrentMinutesNotifier, int>(
  CurrentMinutesNotifier.new,
);

class CurrentMinutesNotifier extends Notifier<int> {
  @override
  int build() => getCurrentLocalMinutes(ref.read(clockProvider)());

  void refresh() {
    final current = getCurrentLocalMinutes(ref.read(clockProvider)());
    if (state != current) {
      state = current;
    }
  }
}

final dismissedReminderDateProvider =
    NotifierProvider<DismissedReminderDateNotifier, String?>(
      DismissedReminderDateNotifier.new,
    );

class DismissedReminderDateNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void hydrate(String? date) {
    if (state != date) state = date;
  }

  Future<void> dismissForToday(String today) async {
    state = today;
    await ref
        .read(androidPlatformServiceProvider)
        .setDismissedReminderDate(today);
  }
}

final transactionCountProvider = StreamProvider<int>((ref) {
  return ref.watch(repositoryProvider).watchTransactionCount();
});

final todayProvider = NotifierProvider<TodayNotifier, String>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<String> {
  @override
  String build() => todayDate(ref.read(clockProvider)());

  void refresh() {
    final current = todayDate(ref.read(clockProvider)());
    if (state != current) {
      state = current;
    }
  }
}

final paydayRolledBannerProvider =
    NotifierProvider<PaydayRolledBannerNotifier, bool>(
      PaydayRolledBannerNotifier.new,
    );

class PaydayRolledBannerNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;
  void dismiss() => state = false;
}

final activeTabProvider = NotifierProvider<ActiveTabNotifier, int>(
  ActiveTabNotifier.new,
);

class ActiveTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) => state = index.clamp(0, 2);
}

class AppToastData {
  const AppToastData({
    required this.id,
    required this.message,
    this.undoLabel = UiStrings.undoButton,
    this.onUndo,
  });

  final int id;
  final String message;
  final String undoLabel;
  final FutureOr<void> Function()? onUndo;
}

final toastProvider = NotifierProvider<ToastNotifier, AppToastData?>(
  ToastNotifier.new,
);

class ToastNotifier extends Notifier<AppToastData?> {
  Timer? _timer;
  int _nextId = 0;

  @override
  AppToastData? build() {
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });
    return null;
  }

  void show({
    required String message,
    String undoLabel = UiStrings.undoButton,
    FutureOr<void> Function()? onUndo,
  }) {
    _timer?.cancel();
    final id = ++_nextId;
    state = AppToastData(
      id: id,
      message: message,
      undoLabel: undoLabel,
      onUndo: onUndo,
    );
    _timer = Timer(const Duration(seconds: 5), () {
      if (state?.id == id) {
        state = null;
        _timer = null;
      }
    });
  }

  void dismiss() {
    _timer?.cancel();
    _timer = null;
    state = null;
  }

  Future<void> triggerUndo() async {
    _timer?.cancel();
    _timer = null;
    final current = state;
    state = null;
    if (current?.onUndo != null) {
      await current!.onUndo!();
    }
  }
}

enum MascotReactionKind { saveNod, tapHop, milestoneBurst }

class MascotReactionEvent {
  const MascotReactionEvent({
    this.tick = 0,
    this.kind = MascotReactionKind.saveNod,
  });

  final int tick;
  final MascotReactionKind kind;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MascotReactionEvent && tick == other.tick && kind == other.kind;

  @override
  int get hashCode => Object.hash(tick, kind);
}

final mascotReactionTickProvider =
    NotifierProvider<MascotReactionNotifier, MascotReactionEvent>(
      MascotReactionNotifier.new,
    );

class MascotReactionNotifier extends Notifier<MascotReactionEvent> {
  @override
  MascotReactionEvent build() => const MascotReactionEvent();

  void trigger([MascotReactionKind kind = MascotReactionKind.saveNod]) {
    state = MascotReactionEvent(tick: state.tick + 1, kind: kind);
  }

  void triggerMilestone() => trigger(MascotReactionKind.milestoneBurst);
}

final mascotCelebrationProvider =
    NotifierProvider<MascotCelebrationNotifier, MascotCelebration?>(
      MascotCelebrationNotifier.new,
    );

class MascotCelebrationNotifier extends Notifier<MascotCelebration?> {
  @override
  MascotCelebration? build() => null;

  void show(MascotCelebration celebration) => state = celebration;

  void clear() {
    if (state != null) state = null;
  }
}

final dayMarksProvider = StreamProvider<List<DayMarkRecord>>((ref) {
  return ref.watch(repositoryProvider).watchDayMarks();
});

final loggedTransactionDatesProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(repositoryProvider).watchLoggedTransactionDates();
});

final streakProvider = Provider<StreakSummary>((ref) {
  final txDates = ref.watch(loggedTransactionDatesProvider).value ?? const {};
  final dayMarks = ref.watch(dayMarksProvider).value ?? const [];
  final today = ref.watch(todayProvider);
  final merged = <String>{
    ...txDates,
    for (final m in dayMarks)
      if (m.kind == 'no_spend') m.date,
  };
  return computeStreakFromDates(loggedDates: merged, today: today);
});

enum HistoryFilter { all, expense, income }

class HistoryQueryFilter {
  const HistoryQueryFilter({
    this.categoryId,
    this.startDate,
    this.endDate,
  });

  final String? categoryId;
  final String? startDate;
  final String? endDate;

  bool get isEmpty =>
      categoryId == null && startDate == null && endDate == null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HistoryQueryFilter &&
          categoryId == other.categoryId &&
          startDate == other.startDate &&
          endDate == other.endDate;

  @override
  int get hashCode => Object.hash(categoryId, startDate, endDate);
}

final historyQueryFilterProvider =
    NotifierProvider<HistoryQueryFilterNotifier, HistoryQueryFilter>(
      HistoryQueryFilterNotifier.new,
    );

class HistoryQueryFilterNotifier extends Notifier<HistoryQueryFilter> {
  @override
  HistoryQueryFilter build() => const HistoryQueryFilter();

  void setFilter(HistoryQueryFilter filter) => state = filter;
  void clear() => state = const HistoryQueryFilter();
}

final historyFilterProvider =
    NotifierProvider<HistoryFilterNotifier, HistoryFilter>(
      HistoryFilterNotifier.new,
    );

class HistoryFilterNotifier extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() => HistoryFilter.all;

  void setFilter(HistoryFilter filter) => state = filter;
}

final settingsProvider = StreamProvider<AppSettings?>((ref) {
  return ref.watch(repositoryProvider).watchSettings();
});

final categoriesProvider = StreamProvider<List<CategoryRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllCategories();
});

final keywordOverridesProvider = StreamProvider<List<KeywordOverrideRecord>>((
  ref,
) {
  return ref.watch(repositoryProvider).watchAllKeywordOverrides();
});

final categoryMapProvider = Provider<Map<String, CategoryRecord>>((ref) {
  final categories = ref.watch(categoriesProvider).value ?? const [];
  return {for (final c in categories) c.id: c};
});

final goalIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(repositoryProvider).watchGoalIds();
});

/// Returns null while loading or on error so callers fail closed on PA-10.
Set<String>? safeLoadedGoalIds(AsyncValue<Set<String>> asyncGoalIds) {
  return asyncGoalIds.hasValue && !asyncGoalIds.hasError
      ? asyncGoalIds.value
      : null;
}

final selectableCategoriesProvider =
    Provider.family<List<CategoryRecord>, CategoryKind>((ref, kind) {
      final categories = ref.watch(categoriesProvider).value ?? const [];
      return getSelectableCategories(categories, kind);
    });

final templatesProvider = StreamProvider<List<TemplateRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllTemplates();
});

final topTemplatesProvider = Provider<List<TemplateRecord>>((ref) {
  final templates = ref.watch(templatesProvider).value ?? const [];
  if (templates.isEmpty) return const [];
  final sorted = [...templates]
    ..sort((a, b) {
      final byUsage = b.usageCount.compareTo(a.usageCount);
      if (byUsage != 0) return byUsage;
      return a.order.compareTo(b.order);
    });
  return sorted.take(3).toList();
});

final transactionsProvider = StreamProvider<List<TransactionRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllTransactions();
});

final filteredTransactionsProvider =
    StreamProvider.family<List<TransactionRecord>, HistoryFilter>((
      ref,
      filter,
    ) {
      final queryFilter = ref.watch(historyQueryFilterProvider);
      final type = switch (filter) {
        HistoryFilter.all => null,
        HistoryFilter.expense => TransactionType.expense,
        HistoryFilter.income => TransactionType.income,
      };
      return ref
          .watch(repositoryProvider)
          .watchTransactions(
            filterType: type,
            includeSignedAdjustments: true,
            categoryId: queryFilter.categoryId,
            startDate: queryFilter.startDate,
            endDate: queryFilter.endDate,
          );
    });

sealed class HistoryListItem {
  const HistoryListItem();
}

final class HistoryDateHeader extends HistoryListItem {
  const HistoryDateHeader({
    required this.date,
    required this.dailyExpense,
    required this.hasTopGap,
  });

  final String date;
  final int dailyExpense;
  final bool hasTopGap;
}

final class HistoryTxItem extends HistoryListItem {
  const HistoryTxItem({
    required this.tx,
    required this.isFirst,
    required this.isLast,
  });

  final TransactionRecord tx;
  final bool isFirst;
  final bool isLast;
}

final historyListItemsProvider = Provider<AsyncValue<List<HistoryListItem>>>((
  ref,
) {
  final filter = ref.watch(historyFilterProvider);
  final txsAsync = ref.watch(filteredTransactionsProvider(filter));
  final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));

  return txsAsync.whenData((rows) {
    if (rows.isEmpty) return const [];
    final items = <HistoryListItem>[];
    var i = 0;
    while (i < rows.length) {
      final date = rows[i].date;
      var end = i;
      var dailyExpense = 0;
      while (end < rows.length && rows[end].date == date) {
        final tx = rows[end];
        if (tx.type == TransactionType.expense &&
            !isLinkedGoalTransaction(tx, loadedGoalIds)) {
          dailyExpense += tx.amount;
        }
        end++;
      }
      items.add(
        HistoryDateHeader(
          date: date,
          dailyExpense: dailyExpense,
          hasTopGap: i > 0,
        ),
      );
      for (var j = i; j < end; j++) {
        items.add(
          HistoryTxItem(
            tx: rows[j],
            isFirst: j == i,
            isLast: j == end - 1,
          ),
        );
      }
      i = end;
    }
    return items;
  });
});

final balancesProvider =
    StreamProvider<({int currentBalance, int spentToday})?>((ref) {
      final input = ref.watch(
        settingsProvider.select((s) {
          final v = s.value;
          if (v == null) return null;
          return (
            openingBalance: v.openingBalance,
            openingDate: v.openingDate,
          );
        }),
      );
      if (input == null) return Stream.value(null);
      final currentToday = ref.watch(todayProvider);
      return ref
          .watch(repositoryProvider)
          .watchBalances(
            openingBalance: input.openingBalance,
            openingDate: input.openingDate,
            today: currentToday,
          );
    });

final todayTopTransactionsProvider = StreamProvider<List<TransactionRecord>>((
  ref,
) {
  final currentToday = ref.watch(todayProvider);
  return ref
      .watch(repositoryProvider)
      .watchTodayTopTransactions(currentToday, limit: 3);
});

final homeStateProvider = Provider<HomeStateResult?>((ref) {
  final allowanceInput = ref.watch(
    settingsProvider.select((s) {
      final val = s.value;
      if (val == null) return null;
      return (
        nextPayday: val.nextPayday,
        tanggalTuaThreshold: val.tanggalTuaThreshold,
      );
    }),
  );
  final balances = ref.watch(balancesProvider).value;
  final currentToday = ref.watch(todayProvider);
  if (allowanceInput == null || balances == null) return null;

  return getHomeState(
    today: currentToday,
    nextPayday: allowanceInput.nextPayday,
    currentBalance: balances.currentBalance,
    spentToday: balances.spentToday,
    tanggalTuaThreshold: allowanceInput.tanggalTuaThreshold,
  );
});

class SummaryPeriodState {
  const SummaryPeriodState({
    required this.kind,
    required this.anchorDate,
  });

  final PeriodKind kind;
  final String anchorDate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SummaryPeriodState &&
          kind == other.kind &&
          anchorDate == other.anchorDate;

  @override
  int get hashCode => Object.hash(kind, anchorDate);
}

final summaryPeriodProvider =
    NotifierProvider<SummaryPeriodNotifier, SummaryPeriodState>(
      SummaryPeriodNotifier.new,
    );

class SummaryPeriodNotifier extends Notifier<SummaryPeriodState> {
  @override
  SummaryPeriodState build() => SummaryPeriodState(
    kind: PeriodKind.week,
    anchorDate: ref.watch(todayProvider),
  );

  void setKind(PeriodKind kind) {
    if (state.kind == kind) return;
    state = SummaryPeriodState(kind: kind, anchorDate: state.anchorDate);
  }

  void shift(int delta) {
    final range = getPeriodRange(state.kind, state.anchorDate);
    final shifted = shiftPeriod(range, delta);
    state = SummaryPeriodState(kind: state.kind, anchorDate: shifted.start);
  }
}

final summaryWindowTransactionsProvider =
    StreamProvider<List<TransactionRecord>>((ref) {
      final period = ref.watch(summaryPeriodProvider);
      final currentToday = ref.watch(todayProvider);
      final range = getPeriodRange(period.kind, period.anchorDate);
      final prevRange = shiftPeriod(range, -1);
      final sevenDaysAgo = addDays(currentToday, -6);
      final minStart = prevRange.start.compareTo(sevenDaysAgo) < 0
          ? prevRange.start
          : sevenDaysAgo;
      final maxEnd = range.end.compareTo(currentToday) > 0
          ? range.end
          : currentToday;
      return ref
          .watch(repositoryProvider)
          .watchTransactionsInDateRange(minStart, maxEnd);
    });

class SummaryViewData {
  const SummaryViewData({
    required this.range,
    required this.previousRange,
    required this.currentSummary,
    required this.previousSummary,
    required this.comparison,
    required this.insights,
    required this.canPrev,
    required this.canNext,
  });

  final PeriodRange range;
  final PeriodRange previousRange;
  final PeriodSummary currentSummary;
  final PeriodSummary previousSummary;
  final PeriodComparison comparison;
  final List<InsightItem> insights;
  final bool canPrev;
  final bool canNext;
}

final summaryViewDataProvider = Provider<AsyncValue<SummaryViewData>>((ref) {
  final period = ref.watch(summaryPeriodProvider);
  final currentToday = ref.watch(todayProvider);
  final openingDate = ref.watch(
    settingsProvider.select((s) => s.value?.openingDate),
  );
  final homeState = ref.watch(homeStateProvider);
  final catMap = ref.watch(categoryMapProvider);
  final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));
  final windowAsync = ref.watch(summaryWindowTransactionsProvider);

  if (openingDate == null || homeState == null) {
    return const AsyncValue.loading();
  }

  final range = getPeriodRange(period.kind, period.anchorDate);
  final previousRange = shiftPeriod(range, -1);
  final categoryNames = {for (final e in catMap.entries) e.key: e.value.name};

  return windowAsync.whenData((rows) {
    final currentSummary = summarize(
      transactions: rows,
      range: range,
      today: currentToday,
      openingDate: openingDate,
      existingGoalIds: loadedGoalIds,
    );
    final previousSummary = summarize(
      transactions: rows,
      range: previousRange,
      today: currentToday,
      openingDate: openingDate,
      existingGoalIds: loadedGoalIds,
    );
    final comparison = comparePeriods(
      currentSummary,
      previousSummary,
      currentToday,
    );
    final insights = generateInsights(
      transactions: rows,
      currentSummary: currentSummary,
      previousRange: previousRange,
      categoryNames: categoryNames,
      today: currentToday,
      openingDate: openingDate,
      currentBalance: homeState.currentBalance,
      daysLeft: homeState.daysLeft,
      existingGoalIds: loadedGoalIds,
    );

    return SummaryViewData(
      range: range,
      previousRange: previousRange,
      currentSummary: currentSummary,
      previousSummary: previousSummary,
      comparison: comparison,
      insights: insights,
      canPrev: canGoPreviousPeriod(range, openingDate),
      canNext: canGoNextPeriod(range, currentToday),
    );
  });
});

final budgetsProvider = StreamProvider<List<BudgetRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllBudgets();
});

final budgetWindowExpensesProvider = StreamProvider<List<TransactionRecord>>((
  ref,
) {
  final hasBudgets = ref.watch(
    budgetsProvider.select((b) => (b.value ?? const []).isNotEmpty),
  );
  if (!hasBudgets) {
    return Stream.value(const <TransactionRecord>[]);
  }
  final currentToday = ref.watch(todayProvider);
  final window = getBudgetWindowRange(currentToday);
  return ref
      .watch(repositoryProvider)
      .watchBudgetWindowExpenses(window.start, window.end);
});

final budgetEvaluationsProvider = Provider<List<BudgetEvaluation>>((ref) {
  final budgets = ref.watch(budgetsProvider).value ?? const [];
  if (budgets.isEmpty) return const [];
  final expenses = ref.watch(budgetWindowExpensesProvider).value ?? const [];
  final currentToday = ref.watch(todayProvider);
  final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));
  return evaluateAllBudgets(
    budgets: budgets,
    transactions: expenses,
    today: currentToday,
    existingGoalIds: loadedGoalIds,
  );
});

final budgetHomeAlertProvider = Provider<({String text, bool hasHabis})?>((
  ref,
) {
  final evals = ref.watch(budgetEvaluationsProvider);
  if (evals.isEmpty) return null;
  final catMap = ref.watch(categoryMapProvider);
  final categoryNames = {for (final e in catMap.entries) e.key: e.value.name};
  final text = formatBudgetHomeAlert(
    evaluations: evals,
    categoryNames: categoryNames,
  );
  if (text == null) return null;
  return (
    text: text,
    hasHabis: evals.any((e) => e.status == BudgetStatus.habis),
  );
});

final goalsProvider = StreamProvider<List<GoalRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllGoals();
});

final goalTransactionsProvider = StreamProvider<List<TransactionRecord>>((ref) {
  final hasGoals = ref.watch(
    goalsProvider.select((g) => (g.value ?? const []).isNotEmpty),
  );
  if (!hasGoals) {
    return Stream.value(const <TransactionRecord>[]);
  }
  return ref.watch(repositoryProvider).watchGoalTransactions();
});

final goalMetricsMapProvider = Provider<Map<String, GoalMetrics>>((ref) {
  final goals = ref.watch(goalsProvider).value ?? const [];
  if (goals.isEmpty) return const {};
  final goalTxs = ref.watch(goalTransactionsProvider).value ?? const [];
  final currentToday = ref.watch(todayProvider);
  final currentDailyAllowance =
      ref.watch(homeStateProvider.select((h) => h?.dailyAllowance)) ?? 0;

  return {
    for (final g in goals)
      g.id: computeGoalMetrics(
        goal: g,
        saved: computeGoalSaved(goalTxs, g.id),
        today: currentToday,
        currentDailyAllowance: currentDailyAllowance,
      ),
  };
});

final primaryActiveGoalProvider =
    Provider<({GoalRecord goal, GoalMetrics metrics})?>((ref) {
      final goals = ref.watch(goalsProvider).value ?? const [];
      final primary = pickPrimaryActiveGoal(goals);
      if (primary == null) return null;
      final metrics = ref.watch(goalMetricsMapProvider)[primary.id];
      if (metrics == null) return null;
      return (goal: primary, metrics: metrics);
    });

final activeHomeBannerProvider = Provider<HomeBannerKind?>((ref) {
  final payday = ref.watch(paydayRolledBannerProvider);
  final today = ref.watch(todayProvider);
  final currentMinutes = ref.watch(currentMinutesProvider);
  final dismissedDate = ref.watch(dismissedReminderDateProvider);
  final reminderConfig = ref.watch(
    settingsProvider.select((s) {
      final v = s.value;
      if (v == null) return null;
      return (
        reminderEnabled: v.reminderEnabled,
        reminderTime: v.reminderTime,
        lastExportAt: v.lastExportAt,
        backupSnoozeUntil: v.backupSnoozeUntil,
      );
    }),
  );
  final txDates = ref.watch(loggedTransactionDatesProvider).value ?? const {};
  final dayMarks = ref.watch(dayMarksProvider).value ?? const [];
  final loggedDates = <String>{
    ...txDates,
    for (final m in dayMarks)
      if (m.kind == 'no_spend') m.date,
  };
  final budgetAlert = ref.watch(budgetHomeAlertProvider);
  final txCount = ref.watch(transactionCountProvider).value ?? 0;

  final reminder = reminderConfig != null &&
      shouldShowDailyReminder(
        enabled: reminderConfig.reminderEnabled,
        reminderTime: reminderConfig.reminderTime,
        currentMinutes: currentMinutes,
        today: today,
        dismissedDate: dismissedDate,
        loggedDates: loggedDates,
      );
  final backup = reminderConfig != null &&
      shouldShowBackupReminder(
        transactionsCount: txCount,
        lastExportAt: reminderConfig.lastExportAt,
        backupSnoozeUntil: reminderConfig.backupSnoozeUntil,
        today: today,
      );

  return pickHomeBanner(
    payday: payday,
    reminder: reminder,
    budget: budgetAlert != null,
    backup: backup,
  );
});
