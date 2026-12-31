import 'dates.dart';

enum HomeBannerKind { payday, reminder, budget, iosInstall, backup }

final RegExp _datePrefixRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Shows the backup banner when at least 10 transactions exist, not snoozed,
/// and no export happened in the last 30 days.
bool shouldShowBackupReminder({
  required int transactionsCount,
  required String? lastExportAt,
  required String? backupSnoozeUntil,
  required String today,
}) {
  if (transactionsCount < 10) return false;
  if (backupSnoozeUntil != null && today.compareTo(backupSnoozeUntil) < 0) {
    return false;
  }
  if (lastExportAt == null || lastExportAt.length < 10) return true;

  final exportDate = lastExportAt.substring(0, 10);
  if (!_datePrefixRegex.hasMatch(exportDate)) return true;

  return daysBetween(exportDate, today) > 30;
}

/// Strict single-banner priority: payday > reminder > budget > iosInstall > backup.
HomeBannerKind? pickHomeBanner({
  required bool payday,
  required bool reminder,
  required bool budget,
  bool iosInstall = false,
  required bool backup,
}) {
  if (payday) return HomeBannerKind.payday;
  if (reminder) return HomeBannerKind.reminder;
  if (budget) return HomeBannerKind.budget;
  if (iosInstall) return HomeBannerKind.iosInstall;
  if (backup) return HomeBannerKind.backup;
  return null;
}
