import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/export_import.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/allowance.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/services/backup_export_service.dart';

void main() {
  late AppDatabase db;
  late TanggalTuaRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = TanggalTuaRepository(db);
    await ensureSeeded(db, currentToday: '2026-11-21');
  });

  tearDown(() async {
    await db.close();
  });

  test('imports v1 backup without v2 fields and normalizes paydayRepeat', () async {
    final v1Payload = jsonEncode({
      'app': 'tanggal-tua',
      'schemaVersion': 1,
      'exportedAt': '2026-11-20T09:00:00Z',
      'settings': {
        'id': 'main',
        'schemaVersion': 1,
        'hasOnboarded': true,
        'openingBalance': 500000,
        'openingDate': '2026-11-01',
        'nextPayday': '2026-12-01',
        'paydayDay': 1,
        'tanggalTuaThreshold': 30000,
        'theme': 'dark',
        'lastExportAt': null,
      },
      'categories': [
        {
          'id': 'cat-jajan',
          'kind': 'expense',
          'name': 'Jajan',
          'icon': 'Coffee',
          'tone': 'jajan',
          'keywords': ['kopi'],
          'order': 2,
          'isDefault': true,
        },
      ],
      'templates': [
        {
          'id': 'tpl-1',
          'label': 'Kopi',
          'amount': 18000,
          'categoryId': 'cat-jajan',
          'order': 1,
          'usageCount': 4,
        },
      ],
      'transactions': [
        {
          'id': 'tx-1',
          'type': 'expense',
          'amount': 18000,
          'categoryId': 'cat-jajan',
          'note': 'Kopi',
          'date': '2026-11-18',
          'occurredAt': '2026-11-18T10:00:00Z',
          'source': 'quick',
          'createdAt': '2026-11-18T10:00:00Z',
          'updatedAt': '2026-11-18T10:00:00Z',
        },
      ],
    });

    final count = await importFromJson(db, v1Payload, ImportMode.replace);
    expect(count, 1);

    final settings = await repo.getSettings();
    expect(settings.hasOnboarded, isTrue);
    expect(settings.paydayRepeat, PaydayRepeat.monthly);
    expect(settings.paydayWeekday, isNull);
    expect(settings.theme, ThemePreference.dark);
    expect(settings.reminderTime, '20:00');
    expect(settings.lastCelebratedStreak, 0);

    final txs = await repo.getAllTransactions();
    expect(txs.length, 1);
    expect(txs.first.goalId, isNull);

    final cats = await repo.getAllCategories();
    expect(cats.any((c) => c.id == 'cat-tabungan' && c.isSystem), isTrue);
    expect(cats.any((c) => c.id == 'cat-tarik-tabungan' && c.isSystem), isTrue);

    final v1NoPayday = jsonDecode(v1Payload) as Map<String, dynamic>;
    (v1NoPayday['settings'] as Map<String, dynamic>)['paydayDay'] = null;
    await importFromJson(db, jsonEncode(v1NoPayday), ImportMode.replace);
    expect((await repo.getSettings()).paydayRepeat, PaydayRepeat.none);
  });

  test('round-trips full v2 backup preserving goals, dayMarks, budgets, goalId, and weekly schedule', () async {
    final v2Input = <String, dynamic>{
      'app': 'tanggal-tua',
      'schemaVersion': 2,
      'exportedAt': '2026-11-21T12:00:00Z',
      'settings': {
        'id': 'main',
        'schemaVersion': 2,
        'hasOnboarded': true,
        'openingBalance': 845000,
        'openingDate': '2026-11-21',
        'nextPayday': '2026-11-28',
        'paydayRepeat': 'weekly',
        'paydayDay': null,
        'paydayWeekday': 6,
        'tanggalTuaThreshold': 30000,
        'theme': 'light',
        'lastExportAt': '2026-11-20T08:00:00Z',
        'reminderEnabled': true,
        'reminderTime': '19:30',
        'lastCelebratedStreak': 7,
        'backupSnoozeUntil': '2026-11-28',
        'iosHintDismissed': true,
      },
      'categories': [
        {
          'id': 'cat-jajan',
          'kind': 'expense',
          'name': 'Jajan',
          'icon': 'Coffee',
          'tone': 'jajan',
          'keywords': ['kopi'],
          'order': 2,
          'isDefault': true,
          'isSystem': false,
        },
        {
          'id': 'cat-tabungan',
          'kind': 'expense',
          'name': 'Tabungan',
          'icon': 'PiggyBank',
          'tone': 'kosan',
          'keywords': <String>[],
          'order': 100,
          'isDefault': true,
          'isSystem': true,
        },
      ],
      'templates': [
        {
          'id': 'tpl-kopi',
          'label': 'Kopi',
          'amount': 12000,
          'categoryId': 'cat-jajan',
          'order': 1,
          'usageCount': 9,
        },
      ],
      'transactions': [
        {
          'id': 'tx-save',
          'type': 'expense',
          'amount': 130000,
          'categoryId': 'cat-tabungan',
          'goalId': 'goal-1',
          'note': 'Sisih laptop',
          'date': '2026-11-21',
          'occurredAt': '2026-11-21T09:00:00Z',
          'source': 'form',
          'createdAt': '2026-11-21T09:00:00Z',
          'updatedAt': '2026-11-21T09:00:00Z',
        },
        {
          'id': 'tx-kopi',
          'type': 'expense',
          'amount': 15000,
          'categoryId': 'cat-jajan',
          'goalId': null,
          'note': 'Kopi, "susu"',
          'date': '2026-11-21',
          'occurredAt': '2026-11-21T10:00:00Z',
          'source': 'quick',
          'createdAt': '2026-11-21T10:00:00Z',
          'updatedAt': '2026-11-21T10:00:00Z',
        },
      ],
      'goals': [
        {
          'id': 'goal-1',
          'name': 'Laptop',
          'targetAmount': 8000000,
          'startDate': '2026-11-01',
          'deadline': '2027-06-01',
          'status': 'active',
          'lastMilestone': 25,
          'createdAt': '2026-11-01T00:00:00Z',
        },
      ],
      'dayMarks': [
        {
          'date': '2026-11-19',
          'kind': 'no_spend',
          'createdAt': '2026-11-19T21:00:00Z',
        },
      ],
      'budgets': [
        {
          'categoryId': 'cat-jajan',
          'period': 'month',
          'amount': 300000,
          'createdAt': '2026-11-01T00:00:00Z',
          'updatedAt': '2026-11-10T00:00:00Z',
        },
      ],
    };

    await importFromJson(db, jsonEncode(v2Input), ImportMode.replace);

    // Numeric rules on imported v2 data
    final settings = await repo.getSettings();
    final txs = await repo.getAllTransactions();
    final balances = computeBalances(
      openingBalance: settings.openingBalance,
      openingDate: settings.openingDate,
      today: '2026-11-21',
      transactions: txs,
    );
    expect(balances.currentBalance, 700000);
    expect(balances.spentToday, 15000);

    final rolled = rollPayday('2026-11-28', settings.nextPayday, settings.paydaySchedule);
    expect(rolled, (nextPayday: '2026-12-05', rolled: true));

    // Re-export keeps every v2 table and field intact
    final exported = jsonDecode(
      await exportToJson(db, nowIso: '2026-11-22T00:00:00Z'),
    ) as Map<String, dynamic>;
    expect(exported['app'], 'tanggal-tua');
    expect(exported['schemaVersion'], 2);
    expect(exported['goals'], v2Input['goals']);
    expect(exported['dayMarks'], v2Input['dayMarks']);
    expect(exported['budgets'], v2Input['budgets']);

    final expSettings = exported['settings'] as Map<String, dynamic>;
    expect(expSettings['paydayRepeat'], 'weekly');
    expect(expSettings['paydayWeekday'], 6);
    expect(expSettings['reminderEnabled'], isTrue);
    expect(expSettings['reminderTime'], '19:30');
    expect(expSettings['lastCelebratedStreak'], 7);
    expect(expSettings['backupSnoozeUntil'], '2026-11-28');
    expect(expSettings['iosHintDismissed'], isTrue);
    expect(expSettings['lastExportAt'], '2026-11-22T00:00:00Z');

    final expTxs = exported['transactions'] as List<dynamic>;
    expect(expTxs.any((t) => t['id'] == 'tx-save' && t['goalId'] == 'goal-1'), isTrue);
  });

  test('merge mode skips duplicates and invalid json leaves DB untouched', () async {
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 10000,
      categoryId: 'cat-makan',
      note: 'Awal',
      date: '2026-11-21',
      source: TransactionSource.quick,
    );
    final before = await repo.getAllTransactions();

    expect(
      () => importFromJson(db, '{not valid json', ImportMode.replace),
      throwsFormatException,
    );
    expect(
      () => importFromJson(
        db,
        jsonEncode({'app': 'other-app', 'schemaVersion': 2}),
        ImportMode.replace,
      ),
      throwsFormatException,
    );
    expect((await repo.getAllTransactions()).length, before.length);

    final exported = await exportToJson(db, nowIso: '2026-11-21T10:00:00Z');
    final added = await importFromJson(db, exported, ImportMode.merge);
    expect(added, 0);
    expect((await repo.getAllTransactions()).length, before.length);
  });

  test('CSV export includes UTF-8 BOM, linked column, and formula escaping', () async {
    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'g-1',
            name: 'Tabungan HP',
            targetAmount: 3000000,
            startDate: '2026-11-01',
            deadline: '2027-05-01',
            status: 'active',
            createdAt: '2026-11-01T00:00:00Z',
          ),
        );
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 10000,
      categoryId: 'cat-tabungan',
      goalId: 'g-1',
      note: '=SUM(A1)',
      date: '2026-11-21',
      source: TransactionSource.form,
    );
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 7000,
      categoryId: 'cat-makan',
      goalId: 'g-missing',
      note: 'Eks tabungan',
      date: '2026-11-21',
      source: TransactionSource.form,
    );
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 5000,
      categoryId: 'cat-jajan',
      note: 'Teh, "manis"',
      date: '2026-11-21',
      source: TransactionSource.quick,
    );

    final csv = await exportToCsv(db);
    expect(csv.startsWith(utf8Bom), isTrue);
    expect(csv, contains('date,type,amount,category,note,linked'));
    expect(csv, contains("'=SUM(A1),ya"));
    expect(csv, contains('Eks tabungan,tidak'));
    expect(csv, contains('"Teh, ""manis""",tidak'));
  });

  test('exportAndShareJsonBackup updates lastExportAt and clears snooze only on success', () async {
    final tempDir = await Directory.systemTemp.createTemp('tt_export_test_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    await repo.updateSettings(
      const SettingsEntriesCompanion(
        lastExportAt: Value('2026-11-01T00:00:00Z'),
        backupSnoozeUntil: Value('2027-01-05'),
      ),
    );

    final dismissedOutcome = await exportAndShareJsonBackup(
      db: db,
      repo: repo,
      today: '2026-12-31',
      nowIso: '2026-12-31T10:00:00Z',
      tempDir: tempDir,
      shareFiles: (_) async => const ShareResult('', ShareResultStatus.dismissed),
    );
    expect(dismissedOutcome, BackupExportOutcome.dismissed);
    final afterDismiss = await repo.getSettings();
    expect(afterDismiss.lastExportAt, '2026-11-01T00:00:00Z');
    expect(afterDismiss.backupSnoozeUntil, '2027-01-05');

    final successOutcome = await exportAndShareJsonBackup(
      db: db,
      repo: repo,
      today: '2026-12-31',
      nowIso: '2026-12-31T10:05:00Z',
      tempDir: tempDir,
      shareFiles: (_) async => const ShareResult('ok', ShareResultStatus.success),
    );
    expect(successOutcome, BackupExportOutcome.shared);
    final afterSuccess = await repo.getSettings();
    expect(afterSuccess.lastExportAt, '2026-12-31T10:05:00Z');
    expect(afterSuccess.backupSnoozeUntil, isNull);
  });

  test('exports schemaVersion 2 with optional keywordOverrides and round-trips merge/replace/legacy', () async {
    await repo.upsertKeywordOverride(
      phrase: 'matcha',
      type: TransactionType.expense,
      categoryId: 'cat-jajan',
      updatedAt: '2027-01-01T08:00:00Z',
    );

    final rawExport = await exportToJson(db, nowIso: '2027-01-01T09:00:00Z');
    final decoded = jsonDecode(rawExport) as Map<String, dynamic>;
    expect(decoded['schemaVersion'], 2);
    expect(decoded['keywordOverrides'], [
      {
        'phrase': 'matcha',
        'type': 'expense',
        'categoryId': 'cat-jajan',
        'updatedAt': '2027-01-01T08:00:00Z',
      },
    ]);

    // Merge skips existing phrase and inserts new phrase.
    final mergePayload = jsonDecode(rawExport) as Map<String, dynamic>;
    mergePayload['keywordOverrides'] = [
      {
        'phrase': 'matcha',
        'type': 'expense',
        'categoryId': 'cat-makan',
        'updatedAt': '2027-01-02T08:00:00Z',
      },
      {
        'phrase': 'ojol',
        'type': 'income',
        'categoryId': 'cat-gaji-freelance',
        'updatedAt': '2027-01-02T09:00:00Z',
      },
    ];
    await importFromJson(db, jsonEncode(mergePayload), ImportMode.merge);
    final afterMerge = {
      for (final k in await repo.getAllKeywordOverrides()) k.phrase: k,
    };
    expect(afterMerge.length, 2);
    expect(afterMerge['matcha']!.categoryId, 'cat-jajan');
    expect(afterMerge['ojol']!.type, TransactionType.income);

    // Legacy v2 backup without keywordOverrides imports cleanly on merge (keeps existing) and replace (clears).
    final legacyV2 = jsonDecode(rawExport) as Map<String, dynamic>;
    legacyV2.remove('keywordOverrides');
    await importFromJson(db, jsonEncode(legacyV2), ImportMode.merge);
    expect((await repo.getAllKeywordOverrides()).length, 2);

    await importFromJson(db, jsonEncode(legacyV2), ImportMode.replace);
    expect(await repo.getAllKeywordOverrides(), isEmpty);

    // Replace restores overrides from backup.
    await importFromJson(db, rawExport, ImportMode.replace);
    expect((await repo.getAllKeywordOverrides()).single.phrase, 'matcha');

    // Invalid override rejects whole import without touching DB.
    final invalidOverride = jsonDecode(rawExport) as Map<String, dynamic>;
    invalidOverride['keywordOverrides'] = [
      {
        'phrase': 'bad',
        'type': 'adjustment',
        'categoryId': 'cat-jajan',
        'updatedAt': '2027-01-01T08:00:00Z',
      },
    ];
    expect(
      () => importFromJson(db, jsonEncode(invalidOverride), ImportMode.replace),
      throwsFormatException,
    );
    expect((await repo.getAllKeywordOverrides()).single.phrase, 'matcha');

    final systemCatOverride = jsonDecode(rawExport) as Map<String, dynamic>;
    systemCatOverride['keywordOverrides'] = [
      {
        'phrase': 'tabung',
        'type': 'expense',
        'categoryId': 'cat-tabungan',
        'updatedAt': '2027-01-01T08:00:00Z',
      },
    ];
    expect(
      () => importFromJson(db, jsonEncode(systemCatOverride), ImportMode.replace),
      throwsFormatException,
    );
    expect((await repo.getAllKeywordOverrides()).single.phrase, 'matcha');
  });
}
