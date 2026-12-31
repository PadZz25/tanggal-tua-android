import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/emergency_backup.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  test('createEmergencySqliteBackupFile includes uncommitted WAL pages in standalone sqlite', () async {
    final sourceDir = await Directory.systemTemp.createTemp('tt_wal_src_');
    final exportDir = await Directory.systemTemp.createTemp('tt_wal_out_');
    addTearDown(() async {
      if (sourceDir.existsSync()) await sourceDir.delete(recursive: true);
      if (exportDir.existsSync()) await exportDir.delete(recursive: true);
    });

    final dbFile = File(p.join(sourceDir.path, 'tanggal_tua_db.sqlite'));
    final db = AppDatabase(NativeDatabase(dbFile));
    final repo = TanggalTuaRepository(db);
    await ensureSeeded(db, currentToday: '2026-12-31');
    await repo.completeOnboarding(
      openingBalance: 750000,
      openingDate: '2026-12-01',
      nextPayday: '2027-01-15',
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 15,
      theme: ThemePreference.light,
    );
    await repo.addTransaction(
      type: TransactionType.expense,
      amount: 25000,
      categoryId: 'cat-makan',
      note: 'Nasi padang WAL',
      date: '2026-12-31',
      source: TransactionSource.quick,
    );
    await repo.upsertBudget(
      categoryId: 'cat-makan',
      period: BudgetPeriod.week,
      amount: 200000,
    );
    await repo.createGoal(
      name: 'Tabungan WAL',
      targetAmount: 300000,
      deadline: '2027-02-28',
      today: '2026-12-31',
    );
    await repo.markNoSpendDay('2026-12-30');

    // Keep DB open so latest committed writes live in the `-wal` file.
    final walFile = File('${dbFile.path}-wal');
    expect(walFile.existsSync(), isTrue);
    expect(walFile.lengthSync(), greaterThan(0));

    final exported = await createEmergencySqliteBackupFile(
      sourceDbFile: dbFile,
      outputDir: exportDir,
      filename: 'emergency.sqlite',
    );
    await db.close();

    // Verify exported folder has ONLY standalone `.sqlite` (no `-wal` or `-shm`).
    expect(File('${exported.path}-wal').existsSync(), isFalse);
    expect(exported.lengthSync(), greaterThan(0));

    // Open exported file standalone via sqlite3 readOnly.
    final raw = sql.sqlite3.open(exported.path, mode: sql.OpenMode.readOnly);
    try {
      final txRows = raw.select('SELECT note, amount FROM transactions');
      expect(txRows.any((r) => r['note'] == 'Nasi padang WAL' && r['amount'] == 25000), isTrue);
      final goalRows = raw.select('SELECT name FROM goals');
      expect(goalRows.any((r) => r['name'] == 'Tabungan WAL'), isTrue);
      final budgetRows = raw.select('SELECT amount FROM budgets');
      expect(budgetRows.any((r) => r['amount'] == 200000), isTrue);
      final markRows = raw.select('SELECT date FROM day_marks');
      expect(markRows.any((r) => r['date'] == '2026-12-30'), isTrue);
    } finally {
      raw.close();
    }

    // Also open exported file cleanly via Drift AppDatabase.
    final restoredDb = AppDatabase(NativeDatabase(exported));
    addTearDown(restoredDb.close);
    final restoredRepo = TanggalTuaRepository(restoredDb);
    final restoredTxs = await restoredRepo.getAllTransactions();
    expect(restoredTxs.any((t) => t.note == 'Nasi padang WAL'), isTrue);
    expect((await restoredRepo.getAllGoals()).any((g) => g.name == 'Tabungan WAL'), isTrue);
    expect((await restoredRepo.getAllBudgets()).length, 1);
    expect((await restoredRepo.getAllDayMarks()).any((m) => m.date == '2026-12-30'), isTrue);
  });
}
