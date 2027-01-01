import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/budgets.dart';
import '../domain/dates.dart';
import '../domain/goals.dart';
import '../domain/id.dart';
import '../domain/models.dart';
import '../domain/parser/keywords.dart';
import '../domain/savings.dart';
import 'database.dart';
import 'seed.dart';

TransactionRecord mapTransaction(Transaction row) {
  return TransactionRecord(
    id: row.id,
    type: TransactionType.values.byName(row.type),
    amount: row.amount,
    categoryId: row.categoryId,
    goalId: row.goalId,
    note: row.note,
    date: row.date,
    occurredAt: row.occurredAt,
    source: TransactionSource.values.byName(row.source),
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

CategoryRecord mapCategory(Category row) {
  final decoded = jsonDecode(row.keywordsJson);
  final keywords = decoded is List
      ? decoded.whereType<String>().toList()
      : <String>[];
  return CategoryRecord(
    id: row.id,
    kind: CategoryKind.values.byName(row.kind),
    name: row.name,
    icon: row.icon,
    tone: row.tone,
    keywords: keywords,
    order: row.sortOrder,
    isDefault: row.isDefault,
    isSystem: row.isSystem,
  );
}

TemplateRecord mapTemplate(Template row) {
  return TemplateRecord(
    id: row.id,
    label: row.label,
    amount: row.amount,
    categoryId: row.categoryId,
    order: row.sortOrder,
    usageCount: row.usageCount,
  );
}

AppSettings mapSettings(SettingsEntry row) {
  final repeat = PaydayRepeat.values.firstWhere(
    (v) => v.name == row.paydayRepeat,
    orElse: () =>
        row.paydayDay != null ? PaydayRepeat.monthly : PaydayRepeat.none,
  );
  final theme = ThemePreference.values.firstWhere(
    (v) => v.name == row.theme,
    orElse: () => ThemePreference.system,
  );
  return AppSettings(
    id: row.id,
    schemaVersion: row.schemaVersion,
    hasOnboarded: row.hasOnboarded,
    openingBalance: row.openingBalance,
    openingDate: row.openingDate,
    nextPayday: row.nextPayday,
    paydayRepeat: repeat,
    paydayDay: row.paydayDay,
    paydayWeekday: row.paydayWeekday,
    tanggalTuaThreshold: row.tanggalTuaThreshold,
    theme: theme,
    lastExportAt: row.lastExportAt,
    reminderEnabled: row.reminderEnabled,
    reminderTime: row.reminderTime,
    lastCelebratedStreak: row.lastCelebratedStreak,
    backupSnoozeUntil: row.backupSnoozeUntil,
    iosHintDismissed: row.iosHintDismissed,
  );
}

GoalRecord mapGoal(Goal row) {
  return GoalRecord(
    id: row.id,
    name: row.name,
    targetAmount: row.targetAmount,
    startDate: row.startDate,
    deadline: row.deadline,
    status: GoalStatus.values.byName(row.status),
    lastMilestone: row.lastMilestone,
    createdAt: row.createdAt,
  );
}

DayMarkRecord mapDayMark(DayMark row) {
  return DayMarkRecord(
    date: row.date,
    kind: row.kind,
    createdAt: row.createdAt,
  );
}

BudgetRecord mapBudget(Budget row) {
  return BudgetRecord(
    categoryId: row.categoryId,
    period: BudgetPeriod.values.byName(row.period),
    amount: row.amount,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

KeywordOverrideRecord mapKeywordOverride(KeywordOverride row) {
  return KeywordOverrideRecord(
    phrase: row.phrase,
    type: TransactionType.values.byName(row.type),
    categoryId: row.categoryId,
    updatedAt: row.updatedAt,
  );
}

KeywordOverridesCompanion keywordOverrideToCompanion(KeywordOverrideRecord r) {
  return KeywordOverridesCompanion.insert(
    phrase: r.phrase,
    type: r.type.name,
    categoryId: r.categoryId,
    updatedAt: r.updatedAt,
  );
}

TransactionsCompanion transactionToCompanion(TransactionRecord tx) {
  return TransactionsCompanion.insert(
    id: tx.id,
    type: tx.type.name,
    amount: tx.amount,
    categoryId: Value(tx.categoryId),
    goalId: Value(tx.goalId),
    note: tx.note,
    date: tx.date,
    occurredAt: tx.occurredAt,
    source: tx.source.name,
    createdAt: tx.createdAt,
    updatedAt: tx.updatedAt,
  );
}

BudgetsCompanion budgetToCompanion(BudgetRecord b) {
  return BudgetsCompanion.insert(
    categoryId: b.categoryId,
    period: b.period.name,
    amount: b.amount,
    createdAt: b.createdAt,
    updatedAt: b.updatedAt,
  );
}

GoalsCompanion goalToCompanion(GoalRecord g) {
  return GoalsCompanion.insert(
    id: g.id,
    name: g.name,
    targetAmount: g.targetAmount,
    startDate: g.startDate,
    deadline: g.deadline,
    status: g.status.name,
    lastMilestone: Value(g.lastMilestone),
    createdAt: g.createdAt,
  );
}

class DeletedGoalSnapshot {
  const DeletedGoalSnapshot({
    required this.goal,
    required this.transactions,
  });

  final GoalRecord goal;
  final List<TransactionRecord> transactions;
}

class TanggalTuaRepository {
  TanggalTuaRepository(this.db);

  final AppDatabase db;

  Stream<AppSettings?> watchSettings() {
    return (db.select(db.settingsEntries)..where((t) => t.id.equals('main')))
        .watchSingleOrNull()
        .map((row) => row == null ? null : mapSettings(row));
  }

  Future<AppSettings> getSettings() async {
    final row = await (db.select(
      db.settingsEntries,
    )..where((t) => t.id.equals('main'))).getSingleOrNull();
    if (row == null) {
      final created = createDefaultSettings();
      await db.into(db.settingsEntries).insert(settingsToCompanion(created));
      return created;
    }
    return mapSettings(row);
  }

  Future<AppSettings> updateSettings(SettingsEntriesCompanion patch) async {
    await ensureSeeded(db);
    await (db.update(
      db.settingsEntries,
    )..where((t) => t.id.equals('main'))).write(patch);
    return getSettings();
  }

  Future<AppSettings> completeOnboarding({
    required int openingBalance,
    required String openingDate,
    required String nextPayday,
    required PaydayRepeat paydayRepeat,
    int? paydayDay,
    int? paydayWeekday,
    required ThemePreference theme,
  }) {
    return updateSettings(
      SettingsEntriesCompanion(
        hasOnboarded: const Value(true),
        openingBalance: Value(openingBalance),
        openingDate: Value(openingDate),
        nextPayday: Value(nextPayday),
        paydayRepeat: Value(paydayRepeat.name),
        paydayDay: Value(paydayDay),
        paydayWeekday: Value(paydayWeekday),
        theme: Value(theme.name),
      ),
    );
  }

  Future<bool> checkAndRollPayday(String currentToday) async {
    final settings = await getSettings();
    if (!settings.hasOnboarded) return false;
    final rolled = rollPayday(
      currentToday,
      settings.nextPayday,
      settings.paydaySchedule,
    );
    if (!rolled.rolled) return false;
    await updateSettings(
      SettingsEntriesCompanion(nextPayday: Value(rolled.nextPayday)),
    );
    return true;
  }

  Stream<({int currentBalance, int spentToday})> watchBalances({
    required int openingBalance,
    required String openingDate,
    required String today,
  }) {
    return db
        .customSelect(
          '''
          SELECT
            COALESCE(SUM(CASE
              WHEN date >= ?1 AND type IN ('income', 'adjustment') THEN amount
              WHEN date >= ?1 AND type = 'expense' THEN -amount
              ELSE 0
            END), 0) AS delta,
            COALESCE(SUM(CASE
              WHEN date = ?2 AND type = 'expense' AND (goal_id IS NULL OR NOT EXISTS (SELECT 1 FROM goals g WHERE g.id = transactions.goal_id)) THEN amount
              ELSE 0
            END), 0) AS spent_today
          FROM transactions
          ''',
          variables: [
            Variable.withString(openingDate),
            Variable.withString(today),
          ],
          readsFrom: {db.transactions, db.goals},
        )
        .watchSingle()
        .map(
          (row) => (
            currentBalance: openingBalance + row.read<int>('delta'),
            spentToday: row.read<int>('spent_today'),
          ),
        );
  }

  Stream<List<TransactionRecord>> watchTodayTopTransactions(
    String today, {
    int limit = 3,
  }) {
    return (db.select(db.transactions)
          ..where((t) => t.date.equals(today))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(mapTransaction).toList());
  }

  Stream<List<TransactionRecord>> watchTransactionsInDateRange(
    String startDate,
    String endDate,
  ) {
    return watchTransactions(startDate: startDate, endDate: endDate);
  }

  Stream<List<TransactionRecord>> watchTransactions({
    TransactionType? filterType,
    bool includeSignedAdjustments = false,
    String? categoryId,
    String? startDate,
    String? endDate,
  }) {
    final query = db.select(db.transactions);
    query.where((t) {
      Expression<bool>? expr;
      void and(Expression<bool> cond) {
        expr = expr == null ? cond : (expr! & cond);
      }

      if (filterType != null) {
        if (includeSignedAdjustments && filterType == TransactionType.expense) {
          and(
            t.type.equals(TransactionType.expense.name) |
                (t.type.equals(TransactionType.adjustment.name) &
                    t.amount.isSmallerThanValue(0)),
          );
        } else if (includeSignedAdjustments &&
            filterType == TransactionType.income) {
          and(
            t.type.equals(TransactionType.income.name) |
                (t.type.equals(TransactionType.adjustment.name) &
                    t.amount.isBiggerThanValue(0)),
          );
        } else {
          and(t.type.equals(filterType.name));
        }
      }

      if (categoryId != null) {
        if (categoryId == 'cat-lainnya-expense') {
          and(
            t.categoryId.equals(categoryId) |
                (t.categoryId.isNull() &
                    t.type.equals(TransactionType.expense.name)),
          );
        } else if (categoryId == 'cat-lainnya-income') {
          and(
            t.categoryId.equals(categoryId) |
                (t.categoryId.isNull() &
                    t.type.equals(TransactionType.income.name)),
          );
        } else {
          and(t.categoryId.equals(categoryId));
        }
      }

      if (startDate != null) {
        and(t.date.isBiggerOrEqualValue(startDate));
      }
      if (endDate != null) {
        and(t.date.isSmallerOrEqualValue(endDate));
      }

      return expr ?? const Constant(true);
    });
    query.orderBy([
      (t) => OrderingTerm.desc(t.date),
      (t) => OrderingTerm.desc(t.occurredAt),
    ]);
    return query.watch().map((rows) => rows.map(mapTransaction).toList());
  }

  Stream<List<TransactionRecord>> watchAllTransactions() {
    return watchTransactions();
  }

  Future<List<TransactionRecord>> getAllTransactions() async {
    final rows = await (db.select(db.transactions)..orderBy([
          (t) => OrderingTerm.desc(t.date),
          (t) => OrderingTerm.desc(t.occurredAt),
        ]))
        .get();
    return rows.map(mapTransaction).toList();
  }

  Stream<int> watchTransactionCount() {
    return db
        .customSelect(
          'SELECT COUNT(*) AS cnt FROM transactions',
          readsFrom: {db.transactions},
        )
        .watchSingle()
        .map((row) => row.read<int>('cnt'));
  }

  Future<TransactionRecord> addTransaction({
    required TransactionType type,
    required int amount,
    required String? categoryId,
    String? goalId,
    required String note,
    required String date,
    required TransactionSource source,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final tx = TransactionRecord(
      id: generateId(),
      type: type,
      amount: amount,
      categoryId: categoryId,
      goalId: goalId,
      note: note.trim().length > 80 ? note.trim().substring(0, 80) : note.trim(),
      date: date,
      occurredAt: nowIso,
      source: source,
      createdAt: nowIso,
      updatedAt: nowIso,
    );
    await db.into(db.transactions).insert(transactionToCompanion(tx));
    return tx;
  }

  Future<void> updateTransaction(TransactionRecord tx) async {
    final nowIso = DateTime.now().toIso8601String();
    final trimmedNote = tx.note.trim();
    final updated = tx.copyWith(
      note: trimmedNote.length > 80 ? trimmedNote.substring(0, 80) : trimmedNote,
      updatedAt: nowIso,
    );
    await (db.update(db.transactions)..where((t) => t.id.equals(tx.id)))
        .write(transactionToCompanion(updated));
  }

  Future<void> deleteTransaction(String id) async {
    await (db.delete(db.transactions)..where((t) => t.id.equals(id))).go();
  }

  Future<void> restoreTransaction(TransactionRecord tx) async {
    await db
        .into(db.transactions)
        .insertOnConflictUpdate(transactionToCompanion(tx));
  }

  Future<TransactionRecord?> addBalanceAdjustment({
    required int currentBalance,
    required int targetBalance,
    required String date,
  }) async {
    final delta = targetBalance - currentBalance;
    if (delta == 0) return null;
    return addTransaction(
      type: TransactionType.adjustment,
      amount: delta,
      categoryId: null,
      note: 'Koreksi saldo',
      date: date,
      source: TransactionSource.form,
    );
  }

  Stream<List<CategoryRecord>> watchAllCategories() {
    return (db.select(db.categories)
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .watch()
        .map((rows) => rows.map(mapCategory).toList());
  }

  Future<List<CategoryRecord>> getAllCategories() async {
    final rows = await (db.select(
      db.categories,
    )..orderBy([(c) => OrderingTerm.asc(c.sortOrder)])).get();
    return rows.map(mapCategory).toList();
  }

  Stream<List<TemplateRecord>> watchAllTemplates() {
    return (db.select(db.templates)
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch()
        .map((rows) => rows.map(mapTemplate).toList());
  }

  Future<List<TemplateRecord>> getAllTemplates() async {
    final rows = await (db.select(
      db.templates,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
    return rows.map(mapTemplate).toList();
  }

  Future<TemplateRecord> addTemplate({
    required String label,
    required int amount,
    required String categoryId,
  }) async {
    final existing = await getAllTemplates();
    final minOrder = existing.isEmpty
        ? 1
        : existing.map((t) => t.order).reduce((a, b) => a < b ? a : b);
    final cleanLabel = label.trim();
    final template = TemplateRecord(
      id: generateId(),
      label: cleanLabel.length > 40 ? cleanLabel.substring(0, 40) : cleanLabel,
      amount: amount,
      categoryId: categoryId,
      order: minOrder - 1,
      usageCount: 0,
    );
    await db.into(db.templates).insert(templateToCompanion(template));
    return template;
  }

  Future<void> restoreTemplate(TemplateRecord template) async {
    await db
        .into(db.templates)
        .insertOnConflictUpdate(templateToCompanion(template));
  }

  Future<void> updateTemplate(TemplateRecord template) async {
    final cleanLabel = template.label.trim();
    await (db.update(db.templates)..where((t) => t.id.equals(template.id)))
        .write(
          TemplatesCompanion(
            label: Value(
              cleanLabel.length > 40 ? cleanLabel.substring(0, 40) : cleanLabel,
            ),
            amount: Value(template.amount),
            categoryId: Value(template.categoryId),
            sortOrder: Value(template.order),
          ),
        );
  }

  Future<void> deleteTemplate(String id) async {
    await (db.delete(db.templates)..where((t) => t.id.equals(id))).go();
  }

  Future<void> incrementTemplateUsage(String id) async {
    final row = await (db.select(
      db.templates,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await (db.update(db.templates)..where((t) => t.id.equals(id))).write(
      TemplatesCompanion(usageCount: Value(row.usageCount + 1)),
    );
  }

  Future<({TransactionRecord transaction, int previousUsageCount})>
  applyTemplateQuickTap({
    required String templateId,
    required String date,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.templates,
      )..where((t) => t.id.equals(templateId))).getSingle();
      final previousUsageCount = row.usageCount;
      final nowIso = DateTime.now().toIso8601String();
      final trimmed = row.label.trim();
      final tx = TransactionRecord(
        id: generateId(),
        type: TransactionType.expense,
        amount: row.amount,
        categoryId: row.categoryId,
        note: trimmed.length > 80 ? trimmed.substring(0, 80) : trimmed,
        date: date,
        occurredAt: nowIso,
        source: TransactionSource.template,
        createdAt: nowIso,
        updatedAt: nowIso,
      );
      await db.into(db.transactions).insert(transactionToCompanion(tx));
      await (db.update(db.templates)..where((t) => t.id.equals(templateId)))
          .write(TemplatesCompanion(usageCount: Value(previousUsageCount + 1)));
      return (transaction: tx, previousUsageCount: previousUsageCount);
    });
  }

  Future<void> revertTemplateQuickTap({
    required String templateId,
    required String transactionId,
    required int previousUsageCount,
  }) {
    return db.transaction(() async {
      await (db.delete(
        db.transactions,
      )..where((t) => t.id.equals(transactionId))).go();
      await (db.update(db.templates)..where((t) => t.id.equals(templateId)))
          .write(TemplatesCompanion(usageCount: Value(previousUsageCount)));
    });
  }

  Future<void> reorderTemplates(List<TemplateRecord> ordered) async {
    await db.transaction(() async {
      for (var i = 0; i < ordered.length; i++) {
        await (db.update(db.templates)
              ..where((t) => t.id.equals(ordered[i].id)))
            .write(TemplatesCompanion(sortOrder: Value(i + 1)));
      }
    });
  }

  Stream<Set<String>> watchGoalIds() {
    return db
        .select(db.goals)
        .watch()
        .map((rows) => rows.map((g) => g.id).toSet());
  }

  Stream<List<GoalRecord>> watchAllGoals() {
    return (db.select(db.goals)
          ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]))
        .watch()
        .map((rows) => rows.map(mapGoal).toList());
  }

  Future<List<GoalRecord>> getAllGoals() async {
    final rows = await (db.select(
      db.goals,
    )..orderBy([(g) => OrderingTerm.asc(g.createdAt)])).get();
    return rows.map(mapGoal).toList();
  }

  Stream<List<TransactionRecord>> watchGoalTransactions() {
    return (db.select(db.transactions)
          ..where((t) => t.goalId.isNotNull())
          ..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.occurredAt),
          ]))
        .watch()
        .map((rows) => rows.map(mapTransaction).toList());
  }

  Future<List<TransactionRecord>> getGoalTransactionsByGoal(
    String goalId,
  ) async {
    final rows = await (db.select(db.transactions)
          ..where((t) => t.goalId.equals(goalId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.occurredAt),
          ]))
        .get();
    return rows.map(mapTransaction).toList();
  }

  String _clampNote(String raw) {
    final trimmed = raw.trim();
    return trimmed.length > 80 ? trimmed.substring(0, 80) : trimmed;
  }

  Future<int> _computeCurrentBalanceInTx(AppSettings settings) async {
    final row = await db
        .customSelect(
          '''
          SELECT COALESCE(SUM(CASE
            WHEN date >= ?1 AND type IN ('income', 'adjustment') THEN amount
            WHEN date >= ?1 AND type = 'expense' THEN -amount
            ELSE 0
          END), 0) AS delta
          FROM transactions
          ''',
          variables: [Variable.withString(settings.openingDate)],
        )
        .getSingle();
    return settings.openingBalance + row.read<int>('delta');
  }

  Future<GoalRecord> createGoal({
    required String name,
    required int targetAmount,
    required String deadline,
    required String today,
  }) {
    return db.transaction(() async {
      final validation = validateGoalInput(
        name: name,
        targetAmount: targetAmount,
        deadline: deadline,
        today: today,
      );
      if (!validation.ok) {
        throw ArgumentError(validation.error);
      }

      final activeRows = await (db.select(db.goals)
            ..where((g) => g.status.equals(GoalStatus.active.name)))
          .get();
      if (activeRows.length >= maxActiveGoals) {
        throw StateError('Maksimal $maxActiveGoals target aktif sekaligus.');
      }

      final goal = GoalRecord(
        id: generateId(),
        name: name.trim(),
        targetAmount: targetAmount,
        startDate: today,
        deadline: deadline,
        status: GoalStatus.active,
        lastMilestone: 0,
        createdAt: DateTime.now().toIso8601String(),
      );
      await db.into(db.goals).insert(goalToCompanion(goal));
      return goal;
    });
  }

  Future<GoalRecord> updateGoal({
    required String goalId,
    required String name,
    required int targetAmount,
    required String deadline,
    required String today,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final existing = mapGoal(row);
      if (existing.status != GoalStatus.active) {
        throw StateError('Hanya target aktif yang bisa diubah.');
      }

      final validation = validateGoalInput(
        name: name,
        targetAmount: targetAmount,
        deadline: deadline,
        today: today,
      );
      if (!validation.ok) {
        throw ArgumentError(validation.error);
      }

      final txs = await getGoalTransactionsByGoal(goalId);
      final saved = computeGoalSaved(txs, goalId);
      final nextMilestone = computeHighestMilestoneReached(
        saved: saved,
        targetAmount: targetAmount,
      );

      final updated = existing.copyWith(
        name: name.trim(),
        targetAmount: targetAmount,
        deadline: deadline,
        lastMilestone: nextMilestone,
      );
      await (db.update(db.goals)..where((g) => g.id.equals(goalId)))
          .write(goalToCompanion(updated));
      return updated;
    });
  }

  Future<({TransactionRecord transaction, int? milestoneReached, int newSaved})>
  depositToGoal({
    required String goalId,
    required int amount,
    required String today,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status != GoalStatus.active) {
        throw StateError('Target tidak aktif.');
      }

      final settings = await getSettings();
      final currentBalance = await _computeCurrentBalanceInTx(settings);
      final validation = validateGoalDeposit(
        amount: amount,
        currentBalance: currentBalance,
      );
      if (!validation.ok) {
        throw ArgumentError(validation.error);
      }

      final existingTxs = await getGoalTransactionsByGoal(goalId);
      final savedBefore = computeGoalSaved(existingTxs, goalId);
      final nowIso = DateTime.now().toIso8601String();
      final tx = TransactionRecord(
        id: generateId(),
        type: TransactionType.expense,
        amount: amount,
        categoryId: systemCategorySavingId,
        goalId: goal.id,
        note: _clampNote('Sisihkan · ${goal.name}'),
        date: today,
        occurredAt: nowIso,
        source: TransactionSource.form,
        createdAt: nowIso,
        updatedAt: nowIso,
      );
      // Saving does not remove today's no_spend mark (Decision 4 Opsi A).
      await db.into(db.transactions).insert(transactionToCompanion(tx));

      final newSaved = savedBefore + amount;
      final milestone = detectGoalMilestone(
        saved: newSaved,
        targetAmount: goal.targetAmount,
        lastMilestone: goal.lastMilestone,
      );
      if (milestone != null) {
        await (db.update(db.goals)..where((g) => g.id.equals(goalId))).write(
          GoalsCompanion(lastMilestone: Value(milestone)),
        );
      }

      return (
        transaction: tx,
        milestoneReached: milestone,
        newSaved: newSaved,
      );
    });
  }

  Future<({TransactionRecord transaction, int newSaved})> withdrawFromGoal({
    required String goalId,
    required int amount,
    required String today,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status != GoalStatus.active) {
        throw StateError('Target tidak aktif.');
      }

      final existingTxs = await getGoalTransactionsByGoal(goalId);
      final savedBefore = computeGoalSaved(existingTxs, goalId);
      final validation = validateGoalWithdraw(
        amount: amount,
        saved: savedBefore,
      );
      if (!validation.ok) {
        throw ArgumentError(validation.error);
      }

      final nowIso = DateTime.now().toIso8601String();
      final tx = TransactionRecord(
        id: generateId(),
        type: TransactionType.income,
        amount: amount,
        categoryId: systemCategoryWithdrawId,
        goalId: goal.id,
        note: _clampNote('Tarik · ${goal.name}'),
        date: today,
        occurredAt: nowIso,
        source: TransactionSource.form,
        createdAt: nowIso,
        updatedAt: nowIso,
      );
      await db.into(db.transactions).insert(transactionToCompanion(tx));

      return (transaction: tx, newSaved: savedBefore - amount);
    });
  }

  Future<TransactionRecord?> deleteGoalTransaction({
    required String goalId,
    required String txId,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status != GoalStatus.active) {
        throw StateError('Hanya riwayat target aktif yang bisa dihapus.');
      }

      final txs = await getGoalTransactionsByGoal(goalId);
      final target = txs.where((t) => t.id == txId).firstOrNull;
      if (target == null) return null;

      if (!canDeleteGoalTransaction(txs, goalId, txId)) {
        throw StateError(
          'Tidak bisa dihapus karena tabungan terkumpul akan menjadi minus.',
        );
      }

      await (db.delete(db.transactions)..where((t) => t.id.equals(txId))).go();
      return target;
    });
  }

  Future<GoalRecord> completeGoalWithPurchase(String goalId) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status != GoalStatus.active) {
        throw StateError('Target tidak aktif.');
      }
      final txs = await getGoalTransactionsByGoal(goalId);
      final saved = computeGoalSaved(txs, goalId);
      if (saved <= 0) {
        throw StateError('Belum ada tabungan untuk dipakai.');
      }

      final updated = goal.copyWith(status: GoalStatus.completed);
      await (db.update(db.goals)..where((g) => g.id.equals(goalId))).write(
        const GoalsCompanion(status: Value('completed')),
      );
      return updated;
    });
  }

  Future<GoalRecord> hideCompletedGoal(String goalId) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status != GoalStatus.completed) {
        throw StateError('Hanya target selesai yang bisa disembunyikan.');
      }
      final updated = goal.copyWith(status: GoalStatus.archived);
      await (db.update(db.goals)..where((g) => g.id.equals(goalId))).write(
        const GoalsCompanion(status: Value('archived')),
      );
      return updated;
    });
  }

  Future<({GoalRecord goal, int refundedAmount, TransactionRecord? refundTx})>
  archiveGoal({
    required String goalId,
    required String today,
  }) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status == GoalStatus.archived) {
        return (goal: goal, refundedAmount: 0, refundTx: null);
      }

      TransactionRecord? refundTx;
      var refundedAmount = 0;

      if (goal.status == GoalStatus.active) {
        final txs = await getGoalTransactionsByGoal(goalId);
        final saved = computeGoalSaved(txs, goalId);
        if (saved > 0) {
          final nowIso = DateTime.now().toIso8601String();
          refundedAmount = saved;
          refundTx = TransactionRecord(
            id: generateId(),
            type: TransactionType.income,
            amount: saved,
            categoryId: systemCategoryWithdrawId,
            goalId: goal.id,
            note: _clampNote('Kembali dari arsip · ${goal.name}'),
            date: today,
            occurredAt: nowIso,
            source: TransactionSource.form,
            createdAt: nowIso,
            updatedAt: nowIso,
          );
          await db
              .into(db.transactions)
              .insert(transactionToCompanion(refundTx));
        }
      }

      final updated = goal.copyWith(status: GoalStatus.archived);
      await (db.update(db.goals)..where((g) => g.id.equals(goalId))).write(
        const GoalsCompanion(status: Value('archived')),
      );
      return (
        goal: updated,
        refundedAmount: refundedAmount,
        refundTx: refundTx,
      );
    });
  }

  Future<DeletedGoalSnapshot> deleteGoalPermanently(String goalId) {
    return db.transaction(() async {
      final row = await (db.select(
        db.goals,
      )..where((g) => g.id.equals(goalId))).getSingleOrNull();
      if (row == null) {
        throw StateError('Target tidak ditemukan.');
      }
      final goal = mapGoal(row);
      if (goal.status == GoalStatus.completed) {
        throw StateError(
          'Target yang sudah selesai dibeli tidak bisa dihapus permanen.',
        );
      }

      final txs = await getGoalTransactionsByGoal(goalId);
      await (db.delete(db.transactions)..where((t) => t.goalId.equals(goalId)))
          .go();
      await (db.delete(db.goals)..where((g) => g.id.equals(goalId))).go();
      return DeletedGoalSnapshot(goal: goal, transactions: txs);
    });
  }

  Future<void> restoreDeletedGoalSnapshot(DeletedGoalSnapshot snapshot) {
    return db.transaction(() async {
      await db
          .into(db.goals)
          .insertOnConflictUpdate(goalToCompanion(snapshot.goal));
      for (final tx in snapshot.transactions) {
        await db
            .into(db.transactions)
            .insertOnConflictUpdate(transactionToCompanion(tx));
      }
    });
  }

  Stream<Set<String>> watchLoggedTransactionDates() {
    return db
        .customSelect(
          "SELECT DISTINCT date FROM transactions WHERE type IN ('expense', 'income')",
          readsFrom: {db.transactions},
        )
        .watch()
        .map((rows) => rows.map((r) => r.read<String>('date')).toSet());
  }

  Future<Set<String>> getLoggedTransactionDates() async {
    final rows = await db
        .customSelect(
          "SELECT DISTINCT date FROM transactions WHERE type IN ('expense', 'income')",
          readsFrom: {db.transactions},
        )
        .get();
    return rows.map((r) => r.read<String>('date')).toSet();
  }

  Stream<List<DayMarkRecord>> watchDayMarks() {
    return db
        .select(db.dayMarks)
        .watch()
        .map((rows) => rows.map(mapDayMark).toList());
  }

  Future<List<DayMarkRecord>> getAllDayMarks() async {
    final rows = await db.select(db.dayMarks).get();
    return rows.map(mapDayMark).toList();
  }

  Future<DayMarkRecord> markNoSpendDay(String date) async {
    final record = DayMarkRecord(
      date: date,
      kind: 'no_spend',
      createdAt: DateTime.now().toIso8601String(),
    );
    await db
        .into(db.dayMarks)
        .insertOnConflictUpdate(
          DayMarksCompanion.insert(
            date: record.date,
            kind: Value(record.kind),
            createdAt: record.createdAt,
          ),
        );
    return record;
  }

  Future<void> restoreDayMark(DayMarkRecord mark) async {
    await db
        .into(db.dayMarks)
        .insertOnConflictUpdate(
          DayMarksCompanion.insert(
            date: mark.date,
            kind: Value(mark.kind),
            createdAt: mark.createdAt,
          ),
        );
  }

  Future<DayMarkRecord?> removeDayMark(String date) async {
    final existing = await (db.select(
      db.dayMarks,
    )..where((d) => d.date.equals(date))).getSingleOrNull();
    if (existing == null) return null;
    await (db.delete(db.dayMarks)..where((d) => d.date.equals(date))).go();
    return mapDayMark(existing);
  }

  Stream<List<BudgetRecord>> watchAllBudgets() {
    return (db.select(db.budgets)
          ..orderBy([(b) => OrderingTerm.asc(b.categoryId)]))
        .watch()
        .map((rows) => rows.map(mapBudget).toList());
  }

  Future<List<BudgetRecord>> getAllBudgets() async {
    final rows = await (db.select(db.budgets)
          ..orderBy([(b) => OrderingTerm.asc(b.categoryId)]))
        .get();
    return rows.map(mapBudget).toList();
  }

  Future<BudgetRecord> upsertBudget({
    required String categoryId,
    required BudgetPeriod period,
    required int amount,
  }) async {
    if (categoryId.isEmpty ||
        categoryId == systemCategorySavingId ||
        categoryId == systemCategoryWithdrawId) {
      throw ArgumentError(
        'Anggaran hanya berlaku untuk kategori pengeluaran biasa.',
      );
    }

    final cat = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(categoryId))).getSingleOrNull();
    if (cat != null && (cat.kind != CategoryKind.expense.name || cat.isSystem)) {
      throw ArgumentError(
        'Anggaran hanya berlaku untuk kategori pengeluaran biasa.',
      );
    }

    if (amount < minBudgetAmount || amount > maxBudgetAmount) {
      throw ArgumentError(
        'Nominal anggaran harus antara Rp 1.000 sampai Rp 1.000.000.000.',
      );
    }

    final nowIso = DateTime.now().toIso8601String();
    final existing = await (db.select(
      db.budgets,
    )..where((b) => b.categoryId.equals(categoryId))).getSingleOrNull();

    final record = BudgetRecord(
      categoryId: categoryId,
      period: period,
      amount: amount,
      createdAt: existing?.createdAt ?? nowIso,
      updatedAt: nowIso,
    );
    await db
        .into(db.budgets)
        .insertOnConflictUpdate(budgetToCompanion(record));
    return record;
  }

  Future<BudgetRecord?> deleteBudget(String categoryId) async {
    final existing = await (db.select(
      db.budgets,
    )..where((b) => b.categoryId.equals(categoryId))).getSingleOrNull();
    if (existing == null) return null;
    await (db.delete(
      db.budgets,
    )..where((b) => b.categoryId.equals(categoryId))).go();
    return mapBudget(existing);
  }

  Future<void> restoreBudget(BudgetRecord budget) async {
    await db
        .into(db.budgets)
        .insertOnConflictUpdate(budgetToCompanion(budget));
  }

  SimpleSelectStatement<$TransactionsTable, Transaction>
  _budgetWindowExpensesQuery(String startDate, String endDate) {
    return db.select(db.transactions)
      ..where(
        (t) =>
            t.type.equals(TransactionType.expense.name) &
            t.date.isBiggerOrEqualValue(startDate) &
            t.date.isSmallerOrEqualValue(endDate),
      )
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.occurredAt),
      ]);
  }

  Stream<List<TransactionRecord>> watchBudgetWindowExpenses(
    String startDate,
    String endDate,
  ) {
    return _budgetWindowExpensesQuery(startDate, endDate)
        .watch()
        .map((rows) => rows.map(mapTransaction).toList());
  }

  Future<List<TransactionRecord>> getBudgetWindowExpenses(
    String startDate,
    String endDate,
  ) async {
    final rows = await _budgetWindowExpensesQuery(startDate, endDate).get();
    return rows.map(mapTransaction).toList();
  }

  Stream<List<KeywordOverrideRecord>> watchAllKeywordOverrides() {
    return (db.select(db.keywordOverrides)
          ..orderBy([(k) => OrderingTerm.desc(k.updatedAt)]))
        .watch()
        .map((rows) => rows.map(mapKeywordOverride).toList());
  }

  Future<List<KeywordOverrideRecord>> getAllKeywordOverrides() async {
    final rows = await (db.select(db.keywordOverrides)
          ..orderBy([(k) => OrderingTerm.desc(k.updatedAt)]))
        .get();
    return rows.map(mapKeywordOverride).toList();
  }

  Future<KeywordOverrideRecord?> getKeywordOverride(String phrase) async {
    final row = await (db.select(
      db.keywordOverrides,
    )..where((k) => k.phrase.equals(phrase))).getSingleOrNull();
    return row == null ? null : mapKeywordOverride(row);
  }

  Future<KeywordOverrideRecord> upsertKeywordOverride({
    required String phrase,
    required TransactionType type,
    required String categoryId,
    String? updatedAt,
  }) async {
    final cleanPhrase = phrase.trim();
    if (cleanPhrase.isEmpty || cleanPhrase.length > 80) {
      throw ArgumentError('Frasa koreksi tidak valid.');
    }
    if (type != TransactionType.expense && type != TransactionType.income) {
      throw ArgumentError('Jenis koreksi harus keluar atau masuk.');
    }
    if (categoryId.isEmpty ||
        categoryId == systemCategorySavingId ||
        categoryId == systemCategoryWithdrawId) {
      throw ArgumentError('Kategori koreksi tidak valid.');
    }
    final record = KeywordOverrideRecord(
      phrase: cleanPhrase,
      type: type,
      categoryId: categoryId,
      updatedAt: updatedAt ?? DateTime.now().toIso8601String(),
    );
    await db
        .into(db.keywordOverrides)
        .insertOnConflictUpdate(keywordOverrideToCompanion(record));
    return record;
  }

  Future<void> restoreKeywordOverride(KeywordOverrideRecord record) async {
    await db
        .into(db.keywordOverrides)
        .insertOnConflictUpdate(keywordOverrideToCompanion(record));
  }

  Future<void> deleteKeywordOverride(String phrase) async {
    await (db.delete(
      db.keywordOverrides,
    )..where((k) => k.phrase.equals(phrase))).go();
  }

  Future<void> resetAllData([String? currentToday]) async {
    await db.transaction(() async {
      await db.delete(db.transactions).go();
      await db.delete(db.templates).go();
      await db.delete(db.categories).go();
      await db.delete(db.settingsEntries).go();
      await db.delete(db.goals).go();
      await db.delete(db.dayMarks).go();
      await db.delete(db.budgets).go();
      await db.delete(db.keywordOverrides).go();
    });
    await ensureSeeded(db, currentToday: currentToday);
  }

  String fallbackCategoryId(TransactionType type, List<CategoryRecord> cats) {
    final kind = type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final selectable = getSelectableCategories(cats, kind);
    for (final c in selectable) {
      if (c.name.toLowerCase() == 'lainnya') return c.id;
    }
    return selectable.isNotEmpty
        ? selectable.last.id
        : (type == TransactionType.income
              ? 'cat-lainnya-income'
              : 'cat-lainnya-expense');
  }
}
