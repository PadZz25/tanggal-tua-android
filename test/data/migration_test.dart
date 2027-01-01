import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  test('migrates v1 database to v2 preserving all rows and creating indexes', () async {
    final dir = Directory.systemTemp.createTempSync('tt_mig_');
    final dbFile = File(p.join(dir.path, 'v1.sqlite'));
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    // Seed an authentic schemaVersion 1 database matching 0.1.0+1 DDL before Drift migrates it.
    final db = AppDatabase(
      NativeDatabase(
        dbFile,
        setup: (raw) {
          raw.execute('''
            CREATE TABLE transactions (
              id TEXT NOT NULL PRIMARY KEY,
              type TEXT NOT NULL,
              amount INTEGER NOT NULL,
              category_id TEXT NULL,
              goal_id TEXT NULL,
              note TEXT NOT NULL,
              date TEXT NOT NULL,
              occurred_at TEXT NOT NULL,
              source TEXT NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE TABLE categories (
              id TEXT NOT NULL PRIMARY KEY,
              kind TEXT NOT NULL,
              name TEXT NOT NULL,
              icon TEXT NOT NULL,
              tone TEXT NOT NULL,
              keywords_json TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              is_default INTEGER NOT NULL CHECK (is_default IN (0, 1)),
              is_system INTEGER NOT NULL DEFAULT 0 CHECK (is_system IN (0, 1))
            );
            CREATE TABLE templates (
              id TEXT NOT NULL PRIMARY KEY,
              label TEXT NOT NULL,
              amount INTEGER NOT NULL,
              category_id TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              usage_count INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE settings_entries (
              id TEXT NOT NULL PRIMARY KEY,
              schema_version INTEGER NOT NULL DEFAULT 2,
              has_onboarded INTEGER NOT NULL DEFAULT 0 CHECK (has_onboarded IN (0, 1)),
              opening_balance INTEGER NOT NULL DEFAULT 0,
              opening_date TEXT NOT NULL,
              next_payday TEXT NOT NULL,
              payday_repeat TEXT NOT NULL DEFAULT 'monthly',
              payday_day INTEGER NULL,
              payday_weekday INTEGER NULL,
              tanggal_tua_threshold INTEGER NOT NULL DEFAULT 30000,
              theme TEXT NOT NULL DEFAULT 'system',
              last_export_at TEXT NULL,
              reminder_enabled INTEGER NOT NULL DEFAULT 0 CHECK (reminder_enabled IN (0, 1)),
              reminder_time TEXT NOT NULL DEFAULT '20:00',
              last_celebrated_streak INTEGER NOT NULL DEFAULT 0,
              backup_snooze_until TEXT NULL,
              ios_hint_dismissed INTEGER NOT NULL DEFAULT 0 CHECK (ios_hint_dismissed IN (0, 1))
            );
            CREATE TABLE goals (
              id TEXT NOT NULL PRIMARY KEY,
              name TEXT NOT NULL,
              target_amount INTEGER NOT NULL,
              start_date TEXT NOT NULL,
              deadline TEXT NOT NULL,
              status TEXT NOT NULL,
              last_milestone INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
            CREATE TABLE day_marks (
              date TEXT NOT NULL PRIMARY KEY,
              kind TEXT NOT NULL DEFAULT 'no_spend',
              created_at TEXT NOT NULL
            );
            CREATE TABLE budgets (
              category_id TEXT NOT NULL PRIMARY KEY,
              period TEXT NOT NULL,
              amount INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            INSERT INTO settings_entries (
              id, schema_version, has_onboarded, opening_balance, opening_date, next_payday, theme
            ) VALUES ('main', 2, 1, 800000, '2026-12-01', '2027-01-01', 'dark');
            INSERT INTO categories (
              id, kind, name, icon, tone, keywords_json, sort_order, is_default, is_system
            ) VALUES ('cat-jajan', 'expense', 'Jajan', 'Coffee', 'jajan', '["kopi"]', 1, 1, 0);
            INSERT INTO templates (
              id, label, amount, category_id, sort_order, usage_count
            ) VALUES ('tpl-kopi', 'Kopi', 12000, 'cat-jajan', 1, 5);
            INSERT INTO transactions (
              id, type, amount, category_id, goal_id, note, date, occurred_at, source, created_at, updated_at
            ) VALUES ('tx-old', 'expense', 12000, 'cat-jajan', NULL, 'Kopi pagi', '2026-12-20', '2026-12-20T08:00:00Z', 'quick', '2026-12-20T08:00:00Z', '2026-12-20T08:00:00Z');
            INSERT INTO goals (
              id, name, target_amount, start_date, deadline, status, last_milestone, created_at
            ) VALUES ('g-1', 'Laptop', 5000000, '2026-12-01', '2027-06-01', 'active', 0, '2026-12-01T00:00:00Z');
            INSERT INTO day_marks (date, kind, created_at)
            VALUES ('2026-12-19', 'no_spend', '2026-12-19T20:00:00Z');
            INSERT INTO budgets (category_id, period, amount, created_at, updated_at)
            VALUES ('cat-jajan', 'month', 300000, '2026-12-01T00:00:00Z', '2026-12-01T00:00:00Z');
            PRAGMA user_version = 1;
          ''');
        },
      ),
    );
    addTearDown(db.close);
    final repo = TanggalTuaRepository(db);

    final settings = await repo.getSettings();
    expect(settings.hasOnboarded, isTrue);
    expect(settings.openingBalance, 800000);
    expect(settings.theme, ThemePreference.dark);
    expect((await repo.getAllCategories()).single.id, 'cat-jajan');
    expect((await repo.getAllTemplates()).single.id, 'tpl-kopi');
    expect((await repo.getAllTransactions()).single.id, 'tx-old');
    expect((await repo.getAllGoals()).single.id, 'g-1');
    expect((await repo.getAllDayMarks()).single.date, '2026-12-19');
    expect((await repo.getAllBudgets()).single.categoryId, 'cat-jajan');

    final indexes = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'transactions'",
    ).get();
    final names = indexes.map((r) => r.read<String>('name')).toSet();
    expect(names, contains('idx_transactions_date_occurred'));
    expect(names, contains('idx_transactions_type_date'));

    final version = (await db.customSelect('PRAGMA user_version').getSingle())
        .read<int>('user_version');
    expect(version, 3);
    final tables = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'keyword_overrides'",
    ).get();
    expect(tables.length, 1);
  });

  test('migrates v2 database to v3 preserving all rows and creating keyword_overrides table', () async {
    final dir = Directory.systemTemp.createTempSync('tt_mig_v2_');
    final dbFile = File(p.join(dir.path, 'v2.sqlite'));
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    final db = AppDatabase(
      NativeDatabase(
        dbFile,
        setup: (raw) {
          raw.execute('''
            CREATE TABLE transactions (
              id TEXT NOT NULL PRIMARY KEY,
              type TEXT NOT NULL,
              amount INTEGER NOT NULL,
              category_id TEXT NULL,
              goal_id TEXT NULL,
              note TEXT NOT NULL,
              date TEXT NOT NULL,
              occurred_at TEXT NOT NULL,
              source TEXT NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            CREATE INDEX idx_transactions_date_occurred ON transactions (date, occurred_at);
            CREATE INDEX idx_transactions_type_date ON transactions (type, date, occurred_at);
            CREATE TABLE categories (
              id TEXT NOT NULL PRIMARY KEY,
              kind TEXT NOT NULL,
              name TEXT NOT NULL,
              icon TEXT NOT NULL,
              tone TEXT NOT NULL,
              keywords_json TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              is_default INTEGER NOT NULL CHECK (is_default IN (0, 1)),
              is_system INTEGER NOT NULL DEFAULT 0 CHECK (is_system IN (0, 1))
            );
            CREATE TABLE templates (
              id TEXT NOT NULL PRIMARY KEY,
              label TEXT NOT NULL,
              amount INTEGER NOT NULL,
              category_id TEXT NOT NULL,
              sort_order INTEGER NOT NULL,
              usage_count INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE settings_entries (
              id TEXT NOT NULL PRIMARY KEY,
              schema_version INTEGER NOT NULL DEFAULT 2,
              has_onboarded INTEGER NOT NULL DEFAULT 0 CHECK (has_onboarded IN (0, 1)),
              opening_balance INTEGER NOT NULL DEFAULT 0,
              opening_date TEXT NOT NULL,
              next_payday TEXT NOT NULL,
              payday_repeat TEXT NOT NULL DEFAULT 'monthly',
              payday_day INTEGER NULL,
              payday_weekday INTEGER NULL,
              tanggal_tua_threshold INTEGER NOT NULL DEFAULT 30000,
              theme TEXT NOT NULL DEFAULT 'system',
              last_export_at TEXT NULL,
              reminder_enabled INTEGER NOT NULL DEFAULT 0 CHECK (reminder_enabled IN (0, 1)),
              reminder_time TEXT NOT NULL DEFAULT '20:00',
              last_celebrated_streak INTEGER NOT NULL DEFAULT 0,
              backup_snooze_until TEXT NULL,
              ios_hint_dismissed INTEGER NOT NULL DEFAULT 0 CHECK (ios_hint_dismissed IN (0, 1))
            );
            CREATE TABLE goals (
              id TEXT NOT NULL PRIMARY KEY,
              name TEXT NOT NULL,
              target_amount INTEGER NOT NULL,
              start_date TEXT NOT NULL,
              deadline TEXT NOT NULL,
              status TEXT NOT NULL,
              last_milestone INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
            CREATE TABLE day_marks (
              date TEXT NOT NULL PRIMARY KEY,
              kind TEXT NOT NULL DEFAULT 'no_spend',
              created_at TEXT NOT NULL
            );
            CREATE TABLE budgets (
              category_id TEXT NOT NULL PRIMARY KEY,
              period TEXT NOT NULL,
              amount INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            );
            INSERT INTO settings_entries (
              id, schema_version, has_onboarded, opening_balance, opening_date, next_payday, theme
            ) VALUES ('main', 2, 1, 900000, '2026-12-01', '2027-01-10', 'light');
            INSERT INTO categories (
              id, kind, name, icon, tone, keywords_json, sort_order, is_default, is_system
            ) VALUES ('cat-makan', 'expense', 'Makan', 'Utensils', 'makan', '["makan"]', 1, 1, 0);
            INSERT INTO templates (
              id, label, amount, category_id, sort_order, usage_count
            ) VALUES ('tpl-makan', 'Makan', 15000, 'cat-makan', 1, 3);
            INSERT INTO transactions (
              id, type, amount, category_id, goal_id, note, date, occurred_at, source, created_at, updated_at
            ) VALUES ('tx-v2', 'expense', 15000, 'cat-makan', NULL, 'Warteg', '2026-12-29', '2026-12-29T12:00:00Z', 'quick', '2026-12-29T12:00:00Z', '2026-12-29T12:00:00Z');
            INSERT INTO goals (
              id, name, target_amount, start_date, deadline, status, last_milestone, created_at
            ) VALUES ('g-v2', 'Sepatu', 600000, '2026-12-01', '2027-03-01', 'active', 25, '2026-12-01T00:00:00Z');
            INSERT INTO day_marks (date, kind, created_at)
            VALUES ('2026-12-28', 'no_spend', '2026-12-28T20:00:00Z');
            INSERT INTO budgets (category_id, period, amount, created_at, updated_at)
            VALUES ('cat-makan', 'week', 150000, '2026-12-01T00:00:00Z', '2026-12-01T00:00:00Z');
            PRAGMA user_version = 2;
          ''');
        },
      ),
    );
    addTearDown(db.close);
    final repo = TanggalTuaRepository(db);

    final settings = await repo.getSettings();
    expect(settings.hasOnboarded, isTrue);
    expect(settings.openingBalance, 900000);
    expect(settings.nextPayday, '2027-01-10');
    expect((await repo.getAllCategories()).single.id, 'cat-makan');
    expect((await repo.getAllTemplates()).single.id, 'tpl-makan');
    expect((await repo.getAllTransactions()).single.id, 'tx-v2');
    expect((await repo.getAllGoals()).single.id, 'g-v2');
    expect((await repo.getAllDayMarks()).single.date, '2026-12-28');
    expect((await repo.getAllBudgets()).single.categoryId, 'cat-makan');
    expect(await repo.getAllKeywordOverrides(), isEmpty);

    await repo.upsertKeywordOverride(
      phrase: 'matcha',
      type: TransactionType.expense,
      categoryId: 'cat-makan',
      updatedAt: '2027-01-01T09:00:00Z',
    );
    final saved = await repo.getAllKeywordOverrides();
    expect(saved.single.phrase, 'matcha');
    expect(saved.single.categoryId, 'cat-makan');

    final version = (await db.customSelect('PRAGMA user_version').getSingle())
        .read<int>('user_version');
    expect(version, 3);
  });
}
