import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/allowance.dart';
import 'package:tanggaltua/domain/models.dart';

TransactionRecord _tx({
  required String id,
  required TransactionType type,
  required int amount,
  required String date,
  String? categoryId = 'cat-jajan',
  String? goalId,
}) {
  return TransactionRecord(
    id: id,
    type: type,
    amount: amount,
    categoryId: categoryId,
    goalId: goalId,
    note: id,
    date: date,
    occurredAt: '${date}T08:00:00Z',
    source: TransactionSource.quick,
    createdAt: '${date}T08:00:00Z',
    updatedAt: '${date}T08:00:00Z',
  );
}

void main() {
  group('allowance & getHomeState domain contract (SPEC 5.2 & 5.3)', () {
    test('Normal state', () {
      final res = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: 816000,
        spentToday: 29000,
      );
      expect(res.daysLeft, 13);
      expect(res.dailyAllowance, 65000);
      expect(res.remainingToday, 36000);
      expect(res.state, HomeStateKind.normal);
      expect(res.mood, MascotMood.smile);
    });

    test('Tanggal tua state (remaining <= 20%)', () {
      final res = getHomeState(
        today: '2026-11-27',
        nextPayday: '2026-12-01',
        currentBalance: 166000,
        spentToday: 42000,
      );
      expect(res.daysLeft, 4);
      expect(res.dailyAllowance, 52000);
      expect(res.remainingToday, 10000);
      expect(res.state, HomeStateKind.tanggalTua);
      expect(res.mood, MascotMood.flat);
    });

    test('Over state', () {
      final res = getHomeState(
        today: '2026-11-27',
        nextPayday: '2026-12-01',
        currentBalance: 148000,
        spentToday: 60000,
      );
      expect(res.daysLeft, 4);
      expect(res.dailyAllowance, 52000);
      expect(res.remainingToday, -8000);
      expect(res.usedRatio, 1.0);
      expect(res.state, HomeStateKind.over);
      expect(res.mood, MascotMood.oops);
    });

    test('Fresh state', () {
      final res = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: 845000,
        spentToday: 0,
      );
      expect(res.daysLeft, 13);
      expect(res.dailyAllowance, 65000);
      expect(res.remainingToday, 65000);
      expect(res.usedRatio, 0.0);
      expect(res.state, HomeStateKind.fresh);
      expect(res.mood, MascotMood.smile);
    });

    test('Broke state', () {
      final res = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: -20000,
        spentToday: 0,
      );
      expect(res.dailyAllowance, 0);
      expect(res.state, HomeStateKind.broke);
      expect(res.mood, MascotMood.sleepy);
    });

    test('Payday-needed state on and after nextPayday', () {
      final sameDay = getHomeState(
        today: '2026-12-01',
        nextPayday: '2026-12-01',
        currentBalance: 500000,
        spentToday: 0,
      );
      final pastDay = getHomeState(
        today: '2026-12-02',
        nextPayday: '2026-12-01',
        currentBalance: 500000,
        spentToday: 0,
      );
      expect(sameDay.state, HomeStateKind.paydayNeeded);
      expect(pastDay.state, HomeStateKind.paydayNeeded);
    });

    test('Low dailyAllowance < threshold triggers tanggal-tua even with spentToday=0', () {
      final res = getHomeState(
        today: '2026-11-30',
        nextPayday: '2026-12-01',
        currentBalance: 25000,
        spentToday: 0,
      );
      expect(res.daysLeft, 1);
      expect(res.dailyAllowance, 25000);
      expect(res.state, HomeStateKind.tanggalTua);
    });

    test('computeBalances respects openingDate and adjustment', () {
      final balances = computeBalances(
        openingBalance: 500000,
        openingDate: '2026-11-10',
        today: '2026-11-18',
        transactions: [
          _tx(id: 'old', type: TransactionType.expense, amount: 99000, date: '2026-11-09'),
          _tx(id: 'e1', type: TransactionType.expense, amount: 20000, date: '2026-11-15'),
          _tx(id: 'i1', type: TransactionType.income, amount: 100000, date: '2026-11-16'),
          _tx(id: 'a1', type: TransactionType.adjustment, amount: -5000, date: '2026-11-17', categoryId: null),
          _tx(id: 'e2', type: TransactionType.expense, amount: 18000, date: '2026-11-18'),
          _tx(id: 'i2', type: TransactionType.income, amount: 50000, date: '2026-11-18'),
        ],
      );
      expect(balances.currentBalance, 607000);
      expect(balances.spentToday, 18000);
    });

    test('savings transactions (goalId != null) reduce currentBalance without adding to spentToday', () {
      final initial = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: 845000,
        spentToday: 0,
      );
      expect(initial.dailyAllowance, 65000);

      final afterSave = computeBalances(
        openingBalance: 845000,
        openingDate: '2026-11-18',
        today: '2026-11-18',
        transactions: [
          _tx(
            id: 'save-1',
            type: TransactionType.expense,
            amount: 130000,
            date: '2026-11-18',
            categoryId: 'cat-tabungan',
            goalId: 'g1',
          ),
        ],
      );
      expect(afterSave.currentBalance, 715000);
      expect(afterSave.spentToday, 0);
      final afterSaveState = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: afterSave.currentBalance,
        spentToday: afterSave.spentToday,
      );
      expect(afterSaveState.dailyAllowance, 55000);

      final afterWithdraw = computeBalances(
        openingBalance: 845000,
        openingDate: '2026-11-18',
        today: '2026-11-18',
        transactions: [
          _tx(
            id: 'save-1',
            type: TransactionType.expense,
            amount: 130000,
            date: '2026-11-18',
            categoryId: 'cat-tabungan',
            goalId: 'g1',
          ),
          _tx(
            id: 'withdraw-1',
            type: TransactionType.income,
            amount: 130000,
            date: '2026-11-18',
            categoryId: 'cat-tarik-tabungan',
            goalId: 'g1',
          ),
        ],
      );
      expect(afterWithdraw.currentBalance, 845000);
      expect(afterWithdraw.spentToday, 0);
      final afterWithdrawState = getHomeState(
        today: '2026-11-18',
        nextPayday: '2026-12-01',
        currentBalance: afterWithdraw.currentBalance,
        spentToday: afterWithdraw.spentToday,
      );
      expect(afterWithdrawState.dailyAllowance, 65000);
    });

    test('orphan goalId counts in spentToday only when existingGoalIds omits it (fail-closed on null)', () {
      final txs = [
        _tx(
          id: 'active-save',
          type: TransactionType.expense,
          amount: 100000,
          date: '2026-11-18',
          categoryId: 'cat-tabungan',
          goalId: 'goal-active',
        ),
        _tx(
          id: 'orphan-save',
          type: TransactionType.expense,
          amount: 15000,
          date: '2026-11-18',
          categoryId: 'cat-makan',
          goalId: 'goal-missing',
        ),
      ];

      final unknownGoals = computeBalances(
        openingBalance: 500000,
        openingDate: '2026-11-18',
        today: '2026-11-18',
        transactions: txs,
      );
      expect(unknownGoals.currentBalance, 385000);
      expect(unknownGoals.spentToday, 0);

      final loadedGoals = computeBalances(
        openingBalance: 500000,
        openingDate: '2026-11-18',
        today: '2026-11-18',
        transactions: txs,
        existingGoalIds: {'goal-active'},
      );
      expect(loadedGoals.currentBalance, 385000);
      expect(loadedGoals.spentToday, 15000);
    });
  });
}
