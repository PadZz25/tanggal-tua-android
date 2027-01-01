import 'dart:convert';
import 'dart:isolate';

import 'package:drift/drift.dart';

import '../domain/models.dart';
import '../domain/savings.dart';
import '../domain/money.dart';
import '../domain/parser/keywords.dart';
import 'database.dart';
import 'repositories.dart';
import 'seed.dart';

const String utf8Bom = '\uFEFF';
const int _maxImportBytes = 10 * 1024 * 1024;
final RegExp _dateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _timeRegex = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');

enum ImportMode { merge, replace }

Future<String> _encodeJsonInIsolate(Map<String, dynamic> payload) =>
    Isolate.run(() => const JsonEncoder.withIndent('  ').convert(payload));

Future<Object?> _decodeJsonInIsolate(String rawJson) =>
    Isolate.run(() => jsonDecode(rawJson));

Future<String> exportToJson(
  AppDatabase db, {
  String? nowIso,
  bool updateLastExport = true,
}) async {
  await ensureSeeded(db);
  final repo = TanggalTuaRepository(db);
  final exportedAt = nowIso ?? DateTime.now().toIso8601String();
  final settings = updateLastExport
      ? await repo.updateSettings(
          SettingsEntriesCompanion(lastExportAt: Value(exportedAt)),
        )
      : await repo.getSettings();

  final categories = await repo.getAllCategories();
  final templates = await repo.getAllTemplates();
  final transactions = await repo.getAllTransactions();
  final goals = await repo.getAllGoals();
  final dayMarks = await repo.getAllDayMarks();
  final budgets = await repo.getAllBudgets();
  final keywordOverrides = await repo.getAllKeywordOverrides();

  final payload = <String, dynamic>{
    'app': 'tanggal-tua',
    'schemaVersion': currentBackupSchemaVersion,
    'exportedAt': exportedAt,
    'settings': {
      'id': settings.id,
      'schemaVersion': currentBackupSchemaVersion,
      'hasOnboarded': settings.hasOnboarded,
      'openingBalance': settings.openingBalance,
      'openingDate': settings.openingDate,
      'nextPayday': settings.nextPayday,
      'paydayRepeat': settings.paydayRepeat.name,
      'paydayDay': settings.paydayDay,
      'paydayWeekday': settings.paydayWeekday,
      'tanggalTuaThreshold': settings.tanggalTuaThreshold,
      'theme': settings.theme.name,
      'lastExportAt': exportedAt,
      'reminderEnabled': settings.reminderEnabled,
      'reminderTime': settings.reminderTime,
      'lastCelebratedStreak': settings.lastCelebratedStreak,
      'backupSnoozeUntil': settings.backupSnoozeUntil,
      'iosHintDismissed': settings.iosHintDismissed,
    },
    'categories': categories
        .map(
          (c) => {
            'id': c.id,
            'kind': c.kind.name,
            'name': c.name,
            'icon': c.icon,
            'tone': c.tone,
            'keywords': c.keywords,
            'order': c.order,
            'isDefault': c.isDefault,
            'isSystem': c.isSystem,
          },
        )
        .toList(),
    'templates': templates
        .map(
          (t) => {
            'id': t.id,
            'label': t.label,
            'amount': t.amount,
            'categoryId': t.categoryId,
            'order': t.order,
            'usageCount': t.usageCount,
          },
        )
        .toList(),
    'transactions': transactions
        .map(
          (tx) => {
            'id': tx.id,
            'type': tx.type.name,
            'amount': tx.amount,
            'categoryId': tx.categoryId,
            'goalId': tx.goalId,
            'note': tx.note,
            'date': tx.date,
            'occurredAt': tx.occurredAt,
            'source': tx.source.name,
            'createdAt': tx.createdAt,
            'updatedAt': tx.updatedAt,
          },
        )
        .toList(),
    'goals': goals
        .map(
          (g) => {
            'id': g.id,
            'name': g.name,
            'targetAmount': g.targetAmount,
            'startDate': g.startDate,
            'deadline': g.deadline,
            'status': g.status.name,
            'lastMilestone': g.lastMilestone,
            'createdAt': g.createdAt,
          },
        )
        .toList(),
    'dayMarks': dayMarks
        .map(
          (m) => {
            'date': m.date,
            'kind': m.kind,
            'createdAt': m.createdAt,
          },
        )
        .toList(),
    'budgets': budgets
        .map(
          (b) => {
            'categoryId': b.categoryId,
            'period': b.period.name,
            'amount': b.amount,
            'createdAt': b.createdAt,
            'updatedAt': b.updatedAt,
          },
        )
        .toList(),
    'keywordOverrides': keywordOverrides
        .map(
          (k) => {
            'phrase': k.phrase,
            'type': k.type.name,
            'categoryId': k.categoryId,
            'updatedAt': k.updatedAt,
          },
        )
        .toList(),
  };

  return _encodeJsonInIsolate(payload);
}

String _escapeCsvCell(Object value) {
  if (value is num) return value.toString();
  final raw = value.toString();
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(raw) ? "'$raw" : raw;
  if (RegExp(r'[",\r\n]').hasMatch(safe)) {
    return '"${safe.replaceAll('"', '""')}"';
  }
  return safe;
}

Future<String> exportToCsv(AppDatabase db) async {
  await ensureSeeded(db);
  final repo = TanggalTuaRepository(db);
  final categories = await repo.getAllCategories();
  final transactions = await repo.getAllTransactions();
  final existingGoalIds = (await repo.getAllGoals()).map((g) => g.id).toSet();
  final categoryNames = {for (final c in categories) c.id: c.name};

  final rows = <String>['date,type,amount,category,note,linked'];
  for (final tx in transactions) {
    final categoryName = tx.type == TransactionType.adjustment
        ? 'Koreksi saldo'
        : (tx.categoryId != null ? categoryNames[tx.categoryId] : null) ??
              'Lainnya';
    rows.add(
      [
        _escapeCsvCell(tx.date),
        _escapeCsvCell(tx.type.name),
        _escapeCsvCell(tx.amount),
        _escapeCsvCell(categoryName),
        _escapeCsvCell(tx.note),
        _escapeCsvCell(
          isLinkedGoalTransaction(tx, existingGoalIds) ? 'ya' : 'tidak',
        ),
      ].join(','),
    );
  }
  return '$utf8Bom${rows.join('\r\n')}';
}

Never _invalidBackup() {
  throw const FormatException('Struktur data berkas cadangan tidak sesuai.');
}

String _reqNonEmptyString(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is! String || v.isEmpty) _invalidBackup();
  return v;
}

int _reqInt(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is! int) _invalidBackup();
  return v;
}

bool _reqBool(Map<String, dynamic> map, String key) {
  final v = map[key];
  if (v is! bool) _invalidBackup();
  return v;
}

String _reqDate(Map<String, dynamic> map, String key) {
  final v = _reqNonEmptyString(map, key);
  if (!_dateRegex.hasMatch(v)) _invalidBackup();
  return v;
}

T _reqEnum<T extends Enum>(
  Map<String, dynamic> map,
  String key,
  List<T> values,
) {
  final raw = map[key];
  if (raw is! String) _invalidBackup();
  for (final v in values) {
    if (v.name == raw) return v;
  }
  _invalidBackup();
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is! Map<String, dynamic>) _invalidBackup();
  return value;
}

List<Map<String, dynamic>> _asMapList(Object? value, {bool optional = false}) {
  if (value == null && optional) return const [];
  if (value is! List) _invalidBackup();
  return value.map(_asMap).toList();
}

AppSettings _parseSettings(Map<String, dynamic> map) {
  if (map['id'] != 'main') _invalidBackup();
  final schemaVersion = _reqInt(map, 'schemaVersion');
  if (schemaVersion < 1) _invalidBackup();
  final hasOnboarded = _reqBool(map, 'hasOnboarded');
  final openingBalance = _reqInt(map, 'openingBalance');
  if (openingBalance.abs() > maxAmount) _invalidBackup();
  final openingDate = _reqDate(map, 'openingDate');
  final nextPayday = _reqDate(map, 'nextPayday');

  final paydayDayRaw = map['paydayDay'];
  int? paydayDay;
  if (paydayDayRaw != null) {
    if (paydayDayRaw is! int || paydayDayRaw < 1 || paydayDayRaw > 31) {
      _invalidBackup();
    }
    paydayDay = paydayDayRaw;
  }

  final repeatRaw = map['paydayRepeat'];
  final PaydayRepeat paydayRepeat;
  if (repeatRaw == null) {
    paydayRepeat = paydayDay != null ? PaydayRepeat.monthly : PaydayRepeat.none;
  } else {
    paydayRepeat = _reqEnum(map, 'paydayRepeat', PaydayRepeat.values);
  }

  final weekdayRaw = map['paydayWeekday'];
  int? paydayWeekday;
  if (weekdayRaw != null) {
    if (weekdayRaw is! int || weekdayRaw < 1 || weekdayRaw > 7) {
      _invalidBackup();
    }
    paydayWeekday = weekdayRaw;
  }

  final threshold = _reqInt(map, 'tanggalTuaThreshold');
  if (threshold < 1000 || threshold > maxAmount) _invalidBackup();
  final theme = _reqEnum(map, 'theme', ThemePreference.values);

  final lastExportRaw = map['lastExportAt'];
  if (lastExportRaw != null && lastExportRaw is! String) _invalidBackup();

  final reminderEnabledRaw = map['reminderEnabled'];
  if (reminderEnabledRaw != null && reminderEnabledRaw is! bool) {
    _invalidBackup();
  }
  final reminderTimeRaw = map['reminderTime'];
  final reminderTime = reminderTimeRaw == null
      ? '20:00'
      : (reminderTimeRaw is String && _timeRegex.hasMatch(reminderTimeRaw)
            ? reminderTimeRaw
            : _invalidBackup());

  final lastStreakRaw = map['lastCelebratedStreak'];
  if (lastStreakRaw != null && (lastStreakRaw is! int || lastStreakRaw < 0)) {
    _invalidBackup();
  }

  final snoozeRaw = map['backupSnoozeUntil'];
  if (snoozeRaw != null &&
      (snoozeRaw is! String || !_dateRegex.hasMatch(snoozeRaw))) {
    _invalidBackup();
  }

  final iosHintRaw = map['iosHintDismissed'];
  if (iosHintRaw != null && iosHintRaw is! bool) _invalidBackup();

  return AppSettings(
    id: 'main',
    schemaVersion: currentBackupSchemaVersion,
    hasOnboarded: hasOnboarded,
    openingBalance: openingBalance,
    openingDate: openingDate,
    nextPayday: nextPayday,
    paydayRepeat: paydayRepeat,
    paydayDay: paydayDay,
    paydayWeekday: paydayWeekday,
    tanggalTuaThreshold: threshold,
    theme: theme,
    lastExportAt: lastExportRaw as String?,
    reminderEnabled: (reminderEnabledRaw as bool?) ?? false,
    reminderTime: reminderTime,
    lastCelebratedStreak: (lastStreakRaw as int?) ?? 0,
    backupSnoozeUntil: snoozeRaw as String?,
    iosHintDismissed: (iosHintRaw as bool?) ?? false,
  );
}

CategoryRecord _parseCategory(Map<String, dynamic> map) {
  final id = _reqNonEmptyString(map, 'id');
  final kind = _reqEnum(map, 'kind', CategoryKind.values);
  final name = _reqNonEmptyString(map, 'name');
  if (name.length > 40) _invalidBackup();
  final icon = _reqNonEmptyString(map, 'icon');
  final tone = _reqNonEmptyString(map, 'tone');
  final keywordsRaw = map['keywords'];
  if (keywordsRaw is! List || keywordsRaw.any((k) => k is! String)) {
    _invalidBackup();
  }
  final order = _reqInt(map, 'order');
  final isDefault = _reqBool(map, 'isDefault');
  final isSystemRaw = map['isSystem'];
  if (isSystemRaw != null && isSystemRaw is! bool) _invalidBackup();
  final isSystem =
      (isSystemRaw as bool?) ??
      (id == systemCategorySavingId || id == systemCategoryWithdrawId);

  return CategoryRecord(
    id: id,
    kind: kind,
    name: name,
    icon: icon,
    tone: tone,
    keywords: keywordsRaw.cast<String>(),
    order: order,
    isDefault: isDefault,
    isSystem: isSystem,
  );
}

TemplateRecord _parseTemplate(Map<String, dynamic> map) {
  final id = _reqNonEmptyString(map, 'id');
  final label = _reqNonEmptyString(map, 'label');
  if (label.length > 40) _invalidBackup();
  final amount = _reqInt(map, 'amount');
  if (!isValidAmount(amount)) _invalidBackup();
  final categoryId = _reqNonEmptyString(map, 'categoryId');
  final order = _reqInt(map, 'order');
  final usageCount = _reqInt(map, 'usageCount');
  if (usageCount < 0) _invalidBackup();

  return TemplateRecord(
    id: id,
    label: label,
    amount: amount,
    categoryId: categoryId,
    order: order,
    usageCount: usageCount,
  );
}

TransactionRecord _parseTransaction(Map<String, dynamic> map) {
  final id = _reqNonEmptyString(map, 'id');
  final type = _reqEnum(map, 'type', TransactionType.values);
  final amount = _reqInt(map, 'amount');
  if (type == TransactionType.adjustment) {
    if (amount == 0 || amount.abs() > maxAmount) _invalidBackup();
  } else if (!isValidAmount(amount)) {
    _invalidBackup();
  }

  final categoryRaw = map['categoryId'];
  if (categoryRaw != null && (categoryRaw is! String || categoryRaw.isEmpty)) {
    _invalidBackup();
  }
  final goalRaw = map['goalId'];
  if (goalRaw != null && (goalRaw is! String || goalRaw.isEmpty)) {
    _invalidBackup();
  }
  final noteRaw = map['note'];
  if (noteRaw is! String || noteRaw.length > 80) _invalidBackup();

  final date = _reqDate(map, 'date');
  final occurredAt = _reqNonEmptyString(map, 'occurredAt');
  final source = _reqEnum(map, 'source', TransactionSource.values);
  final createdAt = _reqNonEmptyString(map, 'createdAt');
  final updatedAt = _reqNonEmptyString(map, 'updatedAt');

  return TransactionRecord(
    id: id,
    type: type,
    amount: amount,
    categoryId: categoryRaw as String?,
    goalId: goalRaw as String?,
    note: noteRaw,
    date: date,
    occurredAt: occurredAt,
    source: source,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

GoalRecord _parseGoal(Map<String, dynamic> map) {
  final id = _reqNonEmptyString(map, 'id');
  final name = _reqNonEmptyString(map, 'name').trim();
  if (name.isEmpty || name.length > 40) _invalidBackup();
  final targetAmount = _reqInt(map, 'targetAmount');
  if (targetAmount < 10000 || targetAmount > maxAmount) _invalidBackup();
  final startDate = _reqDate(map, 'startDate');
  final deadline = _reqDate(map, 'deadline');
  final status = _reqEnum(map, 'status', GoalStatus.values);
  final lastMilestone = _reqInt(map, 'lastMilestone');
  if (!const {0, 25, 50, 75, 100}.contains(lastMilestone)) _invalidBackup();
  final createdAt = _reqNonEmptyString(map, 'createdAt');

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

DayMarkRecord _parseDayMark(Map<String, dynamic> map) {
  final date = _reqDate(map, 'date');
  if (map['kind'] != 'no_spend') _invalidBackup();
  final createdAt = _reqNonEmptyString(map, 'createdAt');
  return DayMarkRecord(date: date, kind: 'no_spend', createdAt: createdAt);
}

BudgetRecord _parseBudget(Map<String, dynamic> map) {
  final categoryId = _reqNonEmptyString(map, 'categoryId');
  if (categoryId == systemCategorySavingId ||
      categoryId == systemCategoryWithdrawId) {
    _invalidBackup();
  }
  final period = _reqEnum(map, 'period', BudgetPeriod.values);
  final amount = _reqInt(map, 'amount');
  if (amount < 1000 || amount > maxAmount) _invalidBackup();
  final createdAt = _reqNonEmptyString(map, 'createdAt');
  final updatedAt = _reqNonEmptyString(map, 'updatedAt');

  return BudgetRecord(
    categoryId: categoryId,
    period: period,
    amount: amount,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

KeywordOverrideRecord _parseKeywordOverride(Map<String, dynamic> map) {
  final phrase = _reqNonEmptyString(map, 'phrase').trim();
  if (phrase.isEmpty || phrase.length > 80) _invalidBackup();
  final type = _reqEnum(map, 'type', TransactionType.values);
  if (type != TransactionType.expense && type != TransactionType.income) {
    _invalidBackup();
  }
  final categoryId = _reqNonEmptyString(map, 'categoryId');
  if (categoryId == systemCategorySavingId ||
      categoryId == systemCategoryWithdrawId) {
    _invalidBackup();
  }
  final updatedAt = _reqNonEmptyString(map, 'updatedAt');

  return KeywordOverrideRecord(
    phrase: phrase,
    type: type,
    categoryId: categoryId,
    updatedAt: updatedAt,
  );
}

Future<int> importFromJson(
  AppDatabase db,
  String rawJson,
  ImportMode mode,
) async {
  if (utf8.encode(rawJson).length > _maxImportBytes) {
    throw const FormatException('Ukuran berkas melebihi batas maksimal 10 MB.');
  }

  Object? decoded;
  try {
    decoded = await _decodeJsonInIsolate(rawJson);
  } catch (_) {
    throw const FormatException('Format JSON tidak valid.');
  }

  final root = _asMap(decoded);
  if (root['app'] != 'tanggal-tua') _invalidBackup();
  final schemaVersion = _reqInt(root, 'schemaVersion');
  if (schemaVersion != 1 && schemaVersion != 2) _invalidBackup();
  _reqNonEmptyString(root, 'exportedAt');

  final settings = _parseSettings(_asMap(root['settings']));
  final categories = _asMapList(root['categories']).map(_parseCategory).toList();
  final templates = _asMapList(root['templates']).map(_parseTemplate).toList();
  final transactions = _asMapList(root['transactions'])
      .map(_parseTransaction)
      .toList();
  final goals = _asMapList(root['goals'], optional: true).map(_parseGoal).toList();
  final dayMarks = _asMapList(root['dayMarks'], optional: true)
      .map(_parseDayMark)
      .toList();
  final budgets = _asMapList(root['budgets'], optional: true)
      .map(_parseBudget)
      .toList();
  final keywordOverrides = _asMapList(
    root['keywordOverrides'],
    optional: true,
  ).map(_parseKeywordOverride).toList();

  var importedTransactions = 0;

  await db.transaction(() async {
    if (mode == ImportMode.replace) {
      await db.delete(db.transactions).go();
      await db.delete(db.templates).go();
      await db.delete(db.categories).go();
      await db.delete(db.settingsEntries).go();
      await db.delete(db.goals).go();
      await db.delete(db.dayMarks).go();
      await db.delete(db.budgets).go();
      await db.delete(db.keywordOverrides).go();

      await db.into(db.settingsEntries).insert(settingsToCompanion(settings));
      await db.batch((batch) {
        if (categories.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.categories,
            categories.map(categoryToCompanion).toList(),
          );
        }
        if (templates.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.templates,
            templates.map(templateToCompanion).toList(),
          );
        }
        if (transactions.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.transactions,
            transactions.map(transactionToCompanion).toList(),
          );
        }
        if (goals.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.goals,
            goals
                .map(
                  (g) => GoalsCompanion.insert(
                    id: g.id,
                    name: g.name,
                    targetAmount: g.targetAmount,
                    startDate: g.startDate,
                    deadline: g.deadline,
                    status: g.status.name,
                    lastMilestone: Value(g.lastMilestone),
                    createdAt: g.createdAt,
                  ),
                )
                .toList(),
          );
        }
        if (dayMarks.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.dayMarks,
            dayMarks
                .map(
                  (m) => DayMarksCompanion.insert(
                    date: m.date,
                    kind: Value(m.kind),
                    createdAt: m.createdAt,
                  ),
                )
                .toList(),
          );
        }
        if (budgets.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.budgets,
            budgets
                .map(
                  (b) => BudgetsCompanion.insert(
                    categoryId: b.categoryId,
                    period: b.period.name,
                    amount: b.amount,
                    createdAt: b.createdAt,
                    updatedAt: b.updatedAt,
                  ),
                )
                .toList(),
          );
        }
        if (keywordOverrides.isNotEmpty) {
          batch.insertAllOnConflictUpdate(
            db.keywordOverrides,
            keywordOverrides.map(keywordOverrideToCompanion).toList(),
          );
        }
      });
      importedTransactions = transactions.length;
    } else {
      final repo = TanggalTuaRepository(db);
      final currentSettings = await repo.getSettings();
      if (!currentSettings.hasOnboarded && settings.hasOnboarded) {
        await db
            .into(db.settingsEntries)
            .insertOnConflictUpdate(settingsToCompanion(settings));
      }

      final existingCatIds = (await repo.getAllCategories())
          .map((c) => c.id)
          .toSet();
      final existingTplIds = (await repo.getAllTemplates())
          .map((t) => t.id)
          .toSet();
      final existingTxIds = (await repo.getAllTransactions())
          .map((t) => t.id)
          .toSet();
      final existingGoalIds = (await repo.getAllGoals()).map((g) => g.id).toSet();
      final existingMarkDates = (await repo.getAllDayMarks())
          .map((m) => m.date)
          .toSet();
      final existingBudgetCats = (await repo.getAllBudgets())
          .map((b) => b.categoryId)
          .toSet();
      final existingOverridePhrases = (await repo.getAllKeywordOverrides())
          .map((k) => k.phrase)
          .toSet();

      final newCats = categories.where((c) => !existingCatIds.contains(c.id));
      final newTpls = templates.where((t) => !existingTplIds.contains(t.id));
      final newTxs = transactions
          .where((tx) => !existingTxIds.contains(tx.id))
          .toList();
      final newGoals = goals.where((g) => !existingGoalIds.contains(g.id));
      final newMarks = dayMarks.where(
        (m) => !existingMarkDates.contains(m.date),
      );
      final newBudgets = budgets.where(
        (b) => !existingBudgetCats.contains(b.categoryId),
      );
      final newOverrides = keywordOverrides.where(
        (k) => !existingOverridePhrases.contains(k.phrase),
      );

      await db.batch((batch) {
        if (newCats.isNotEmpty) {
          batch.insertAll(
            db.categories,
            newCats.map(categoryToCompanion).toList(),
          );
        }
        if (newTpls.isNotEmpty) {
          batch.insertAll(
            db.templates,
            newTpls.map(templateToCompanion).toList(),
          );
        }
        if (newTxs.isNotEmpty) {
          batch.insertAll(
            db.transactions,
            newTxs.map(transactionToCompanion).toList(),
          );
        }
        if (newGoals.isNotEmpty) {
          batch.insertAll(
            db.goals,
            newGoals
                .map(
                  (g) => GoalsCompanion.insert(
                    id: g.id,
                    name: g.name,
                    targetAmount: g.targetAmount,
                    startDate: g.startDate,
                    deadline: g.deadline,
                    status: g.status.name,
                    lastMilestone: Value(g.lastMilestone),
                    createdAt: g.createdAt,
                  ),
                )
                .toList(),
          );
        }
        if (newMarks.isNotEmpty) {
          batch.insertAll(
            db.dayMarks,
            newMarks
                .map(
                  (m) => DayMarksCompanion.insert(
                    date: m.date,
                    kind: Value(m.kind),
                    createdAt: m.createdAt,
                  ),
                )
                .toList(),
          );
        }
        if (newBudgets.isNotEmpty) {
          batch.insertAll(
            db.budgets,
            newBudgets
                .map(
                  (b) => BudgetsCompanion.insert(
                    categoryId: b.categoryId,
                    period: b.period.name,
                    amount: b.amount,
                    createdAt: b.createdAt,
                    updatedAt: b.updatedAt,
                  ),
                )
                .toList(),
          );
        }
        if (newOverrides.isNotEmpty) {
          batch.insertAll(
            db.keywordOverrides,
            newOverrides.map(keywordOverrideToCompanion).toList(),
          );
        }
      });
      importedTransactions = newTxs.length;
    }
  });

  await ensureSeeded(db);
  return importedTransactions;
}
