import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

@TableIndex(
  name: 'idx_transactions_date_occurred',
  columns: {#date, #occurredAt},
)
@TableIndex(
  name: 'idx_transactions_type_date',
  columns: {#type, #date, #occurredAt},
)
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  IntColumn get amount => integer()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get goalId => text().nullable()();
  TextColumn get note => text()();
  TextColumn get date => text()();
  TextColumn get occurredAt => text()();
  TextColumn get source => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();
  TextColumn get tone => text()();
  TextColumn get keywordsJson => text()();
  IntColumn get sortOrder => integer().named('sort_order')();
  BoolColumn get isDefault => boolean()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Templates extends Table {
  TextColumn get id => text()();
  TextColumn get label => text()();
  IntColumn get amount => integer()();
  TextColumn get categoryId => text()();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get usageCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SettingsEntries extends Table {
  TextColumn get id => text()();
  IntColumn get schemaVersion => integer().withDefault(const Constant(2))();
  BoolColumn get hasOnboarded => boolean().withDefault(const Constant(false))();
  IntColumn get openingBalance => integer().withDefault(const Constant(0))();
  TextColumn get openingDate => text()();
  TextColumn get nextPayday => text()();
  TextColumn get paydayRepeat => text().withDefault(const Constant('monthly'))();
  IntColumn get paydayDay => integer().nullable()();
  IntColumn get paydayWeekday => integer().nullable()();
  IntColumn get tanggalTuaThreshold =>
      integer().withDefault(const Constant(30000))();
  TextColumn get theme => text().withDefault(const Constant('system'))();
  TextColumn get lastExportAt => text().nullable()();
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get reminderTime => text().withDefault(const Constant('20:00'))();
  IntColumn get lastCelebratedStreak =>
      integer().withDefault(const Constant(0))();
  TextColumn get backupSnoozeUntil => text().nullable()();
  BoolColumn get iosHintDismissed =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Goals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()();
  TextColumn get startDate => text()();
  TextColumn get deadline => text()();
  TextColumn get status => text()();
  IntColumn get lastMilestone => integer().withDefault(const Constant(0))();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class DayMarks extends Table {
  TextColumn get date => text()();
  TextColumn get kind => text().withDefault(const Constant('no_spend'))();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {date};
}

class Budgets extends Table {
  TextColumn get categoryId => text()();
  TextColumn get period => text()();
  IntColumn get amount => integer()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {categoryId};
}

class KeywordOverrides extends Table {
  TextColumn get phrase => text()();
  TextColumn get type => text()();
  TextColumn get categoryId => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {phrase};
}

@DriftDatabase(
  tables: [
    Transactions,
    Categories,
    Templates,
    SettingsEntries,
    Goals,
    DayMarks,
    Budgets,
    KeywordOverrides,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'tanggal_tua_db'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createIndex(idxTransactionsDateOccurred);
        await m.createIndex(idxTransactionsTypeDate);
      }
      if (from < 3) {
        await m.createTable(keywordOverrides);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode = WAL;');
    },
  );
}
