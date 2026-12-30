import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/allowance.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  late AppDatabase db;
  late TanggalTuaRepository repo;

  setUp(() async {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = TanggalTuaRepository(db);
    await ensureSeeded(db, currentToday: '2026-12-28');
  });

  tearDown(() async {
    await db.close();
  });

  test('SQL balance and filtered queries match lib/domain on empty DB', () async {
    final sqlBal = await repo
        .watchBalances(
          openingBalance: 500000,
          openingDate: '2026-12-01',
          today: '2026-12-28',
        )
        .first;
    final dartBal = computeBalances(
      openingBalance: 500000,
      openingDate: '2026-12-01',
      today: '2026-12-28',
      transactions: const [],
    );
    expect(sqlBal, dartBal);
    expect(await repo.watchTodayTopTransactions('2026-12-28').first, isEmpty);
    expect(
      await repo.watchTransactions(filterType: TransactionType.expense).first,
      isEmpty,
    );
  });

  test('SQL balance, top-3 today, and filter queries match lib/domain across edge cases', () async {
    const openingBalance = 1000000;
    const openingDate = '2026-12-10';
    const today = '2026-12-28';

    final fixtures = [
      // Before openingDate (ignored in balance and spentToday)
      const TransactionRecord(
        id: 'before-1',
        type: TransactionType.expense,
        amount: 45000,
        categoryId: 'cat-makan',
        note: 'Sebelum opening',
        date: '2026-12-09',
        occurredAt: '2026-12-09T10:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-09T10:00:00Z',
        updatedAt: '2026-12-09T10:00:00Z',
      ),
      const TransactionRecord(
        id: 'before-2',
        type: TransactionType.income,
        amount: 300000,
        categoryId: 'cat-kiriman-ortu',
        note: 'Pemasukan lama',
        date: '2026-12-01',
        occurredAt: '2026-12-01T08:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-01T08:00:00Z',
        updatedAt: '2026-12-01T08:00:00Z',
      ),
      // Exactly on openingDate (included in balance)
      const TransactionRecord(
        id: 'open-1',
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'cat-jajan',
        note: 'Pas opening',
        date: openingDate,
        occurredAt: '2026-12-10T09:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-10T09:00:00Z',
        updatedAt: '2026-12-10T09:00:00Z',
      ),
      // Positive and negative adjustments
      const TransactionRecord(
        id: 'adj-pos',
        type: TransactionType.adjustment,
        amount: 15000,
        categoryId: null,
        note: 'Koreksi naik',
        date: '2026-12-15',
        occurredAt: '2026-12-15T12:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-15T12:00:00Z',
        updatedAt: '2026-12-15T12:00:00Z',
      ),
      const TransactionRecord(
        id: 'adj-neg',
        type: TransactionType.adjustment,
        amount: -7500,
        categoryId: null,
        note: 'Koreksi turun',
        date: today,
        occurredAt: '2026-12-28T07:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T07:00:00Z',
        updatedAt: '2026-12-28T07:00:00Z',
      ),
      // Savings transfer on today (reduces balance, NOT spentToday)
      const TransactionRecord(
        id: 'sav-today',
        type: TransactionType.expense,
        amount: 100000,
        categoryId: 'cat-tabungan',
        goalId: 'goal-laptop',
        note: 'Setor laptop',
        date: today,
        occurredAt: '2026-12-28T08:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T08:00:00Z',
        updatedAt: '2026-12-28T08:00:00Z',
      ),
      // Orphan savings transfer on today (goal does not exist -> counts as spentToday)
      const TransactionRecord(
        id: 'sav-orphan',
        type: TransactionType.expense,
        amount: 15000,
        categoryId: 'cat-makan',
        goalId: 'goal-missing',
        note: 'Eks tabungan',
        date: today,
        occurredAt: '2026-12-28T08:30:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-28T08:30:00Z',
        updatedAt: '2026-12-28T08:30:00Z',
      ),
      // Savings withdrawal on another day (increases balance)
      const TransactionRecord(
        id: 'sav-withdraw',
        type: TransactionType.income,
        amount: 40000,
        categoryId: 'cat-tarik-tabungan',
        goalId: 'goal-laptop',
        note: 'Tarik laptop',
        date: '2026-12-20',
        occurredAt: '2026-12-20T10:00:00Z',
        source: TransactionSource.form,
        createdAt: '2026-12-20T10:00:00Z',
        updatedAt: '2026-12-20T10:00:00Z',
      ),
      // Regular expenses & income on today (4 items to test LIMIT 3 ordering)
      const TransactionRecord(
        id: 'today-1',
        type: TransactionType.expense,
        amount: 12000,
        categoryId: 'cat-jajan',
        note: 'Kopi',
        date: today,
        occurredAt: '2026-12-28T09:00:00Z',
        source: TransactionSource.template,
        createdAt: '2026-12-28T09:00:00Z',
        updatedAt: '2026-12-28T09:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-2',
        type: TransactionType.income,
        amount: 250000,
        categoryId: 'cat-gaji-freelance',
        note: 'Freelance',
        date: today,
        occurredAt: '2026-12-28T11:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-28T11:00:00Z',
        updatedAt: '2026-12-28T11:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-3',
        type: TransactionType.expense,
        amount: 18000,
        categoryId: 'cat-makan',
        note: 'Geprek',
        date: today,
        occurredAt: '2026-12-28T13:00:00Z',
        source: TransactionSource.quick,
        createdAt: '2026-12-28T13:00:00Z',
        updatedAt: '2026-12-28T13:00:00Z',
      ),
      const TransactionRecord(
        id: 'today-4',
        type: TransactionType.expense,
        amount: 2000,
        categoryId: 'cat-transport',
        note: 'Parkir',
        date: today,
        occurredAt: '2026-12-28T14:00:00Z',
        source: TransactionSource.template,
        createdAt: '2026-12-28T14:00:00Z',
        updatedAt: '2026-12-28T14:00:00Z',
      ),
    ];

    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'goal-laptop',
            name: 'Laptop',
            targetAmount: 5000000,
            startDate: '2026-12-01',
            deadline: '2027-06-01',
            status: 'active',
            createdAt: '2026-12-01T00:00:00Z',
          ),
        );
    await db.batch((b) {
      b.insertAll(db.transactions, fixtures.map(transactionToCompanion).toList());
    });

    final all = await repo.getAllTransactions();
    final expectedBalances = computeBalances(
      openingBalance: openingBalance,
      openingDate: openingDate,
      today: today,
      transactions: all,
      existingGoalIds: {'goal-laptop'},
    );
    final sqlBalances = await repo
        .watchBalances(
          openingBalance: openingBalance,
          openingDate: openingDate,
          today: today,
        )
        .first;
    expect(sqlBalances, expectedBalances);
    expect(sqlBalances.spentToday, 47000);

    final sqlTop3 = await repo.watchTodayTopTransactions(today, limit: 3).first;
    final dartTop3 = all.where((t) => t.date == today).take(3).toList();
    expect(sqlTop3, dartTop3);
    expect(sqlTop3.map((t) => t.id), ['today-4', 'today-3', 'today-2']);

    for (final filter in TransactionType.values) {
      final sqlFiltered = await repo
          .watchTransactions(filterType: filter)
          .first;
      final dartFiltered = all.where((t) => t.type == filter).toList();
      expect(sqlFiltered, dartFiltered);
    }

    final sqlExpenseWithAdj = await repo
        .watchTransactions(
          filterType: TransactionType.expense,
          includeSignedAdjustments: true,
        )
        .first;
    expect(sqlExpenseWithAdj.map((t) => t.id), contains('adj-neg'));
    expect(sqlExpenseWithAdj.map((t) => t.id), isNot(contains('adj-pos')));

    final sqlIncomeWithAdj = await repo
        .watchTransactions(
          filterType: TransactionType.income,
          includeSignedAdjustments: true,
        )
        .first;
    expect(sqlIncomeWithAdj.map((t) => t.id), contains('adj-pos'));
    expect(sqlIncomeWithAdj.map((t) => t.id), isNot(contains('adj-neg')));
  });
}
