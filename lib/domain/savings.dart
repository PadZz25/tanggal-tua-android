import 'models.dart';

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
