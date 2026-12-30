import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/savings.dart';

TransactionRecord _tx({
  String id = 'tx-1',
  TransactionType type = TransactionType.expense,
  int amount = 50000,
  String? goalId,
}) => TransactionRecord(
  id: id,
  type: type,
  amount: amount,
  categoryId: type == TransactionType.income
      ? 'cat-tarik-tabungan'
      : 'cat-tabungan',
  goalId: goalId,
  note: 'Setor',
  date: '2026-11-22',
  occurredAt: '2026-11-22T10:00:00Z',
  source: TransactionSource.form,
  createdAt: '2026-11-22T10:00:00Z',
  updatedAt: '2026-11-22T10:00:00Z',
);

void main() {
  test('isLinkedGoalTransaction handles regular, active, orphan, and loading/error', () {
    expect(isLinkedGoalTransaction(_tx(goalId: null), null), isFalse);
    expect(isLinkedGoalTransaction(_tx(goalId: null), {'goal-1'}), isFalse);
    // Fail-closed: unknown goal list (loading/error) keeps goalId locked.
    expect(isLinkedGoalTransaction(_tx(goalId: 'goal-1'), null), isTrue);
    expect(isLinkedGoalTransaction(_tx(goalId: 'goal-1'), {'goal-1'}), isTrue);
    expect(isLinkedGoalTransaction(_tx(goalId: 'goal-orphan'), {'goal-1'}), isFalse);
    expect(isLinkedGoalTransaction(_tx(goalId: 'goal-orphan'), const {}), isFalse);
  });

  test('computeGoalSaved sums deposits minus withdrawals per goalId', () {
    final txs = [
      _tx(id: '1', type: TransactionType.expense, amount: 50000, goalId: 'g-1'),
      _tx(id: '2', type: TransactionType.income, amount: 15000, goalId: 'g-1'),
      _tx(id: '3', type: TransactionType.expense, amount: 90000, goalId: 'g-2'),
      _tx(id: '4', type: TransactionType.expense, amount: 20000, goalId: null),
    ];
    expect(computeGoalSaved(txs, 'g-1'), 35000);
    expect(computeGoalSaved(txs, 'g-2'), 90000);
    expect(computeGoalSaved(txs, 'g-none'), 0);
  });

  test('validateGoalDeposit and validateGoalWithdraw enforce balance limits', () {
    expect(validateGoalDeposit(amount: 0, currentBalance: 50000).ok, isFalse);
    expect(
      validateGoalDeposit(amount: 50001, currentBalance: 50000).error,
      'Uangmu belum cukup untuk disisihkan segitu.',
    );
    expect(validateGoalDeposit(amount: 1000, currentBalance: -5000).ok, isFalse);
    expect(validateGoalDeposit(amount: 50000, currentBalance: 50000).ok, isTrue);

    expect(validateGoalWithdraw(amount: 0, saved: 30000).ok, isFalse);
    expect(validateGoalWithdraw(amount: 30001, saved: 30000).ok, isFalse);
    expect(validateGoalWithdraw(amount: 30000, saved: 30000).ok, isTrue);
  });

  test('canDeleteGoalTransaction prevents negative saved balance', () {
    final txs = [
      _tx(id: 'dep-1', type: TransactionType.expense, amount: 50000, goalId: 'g-1'),
      _tx(id: 'wd-1', type: TransactionType.income, amount: 30000, goalId: 'g-1'),
    ];
    expect(canDeleteGoalTransaction(txs, 'g-1', 'dep-1'), isFalse);
    expect(canDeleteGoalTransaction(txs, 'g-1', 'wd-1'), isTrue);
  });
}
