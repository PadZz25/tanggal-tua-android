import 'dart:math' as math;

import 'models.dart';

class GoalTxValidation {
  const GoalTxValidation({required this.ok, this.error});

  final bool ok;
  final String? error;
}

/// Returns true when a transaction is linked to an existing goal.
/// Fails closed (`true`) when `existingGoalIds` is null (loading or error)
/// so active savings transactions are never treated as orphaned.
bool isLinkedGoalTransaction(
  TransactionRecord tx,
  Set<String>? existingGoalIds,
) {
  final goalId = tx.goalId;
  if (goalId == null) return false;
  if (existingGoalIds == null) return true;
  return existingGoalIds.contains(goalId);
}

int computeGoalSaved(
  Iterable<TransactionRecord> transactions,
  String goalId,
) {
  var saved = 0;
  for (final tx in transactions) {
    if (tx.goalId != goalId) continue;
    if (tx.type == TransactionType.expense) {
      saved += tx.amount;
    } else if (tx.type == TransactionType.income) {
      saved -= tx.amount;
    }
  }
  return saved;
}

GoalTxValidation validateGoalDeposit({
  required int amount,
  required int currentBalance,
}) {
  if (amount < 1) {
    return const GoalTxValidation(ok: false, error: 'Nominal minimal Rp 1.');
  }
  if (amount > math.max(currentBalance, 0)) {
    return const GoalTxValidation(
      ok: false,
      error: 'Uangmu belum cukup untuk disisihkan segitu.',
    );
  }
  return const GoalTxValidation(ok: true);
}

GoalTxValidation validateGoalWithdraw({
  required int amount,
  required int saved,
}) {
  if (amount < 1) {
    return const GoalTxValidation(ok: false, error: 'Nominal minimal Rp 1.');
  }
  if (amount > saved) {
    return const GoalTxValidation(
      ok: false,
      error: 'Nominal melebihi tabungan terkumpul.',
    );
  }
  return const GoalTxValidation(ok: true);
}

bool canDeleteGoalTransaction(
  Iterable<TransactionRecord> transactions,
  String goalId,
  String txId,
) {
  return computeGoalSaved(
        transactions.where((t) => t.id != txId),
        goalId,
      ) >=
      0;
}
