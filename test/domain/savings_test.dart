import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/savings.dart';

TransactionRecord _tx({String? goalId}) => TransactionRecord(
  id: 'tx-1',
  type: TransactionType.expense,
  amount: 50000,
  categoryId: 'cat-tabungan',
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
}
