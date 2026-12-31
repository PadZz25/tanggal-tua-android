final RegExp _timeRegex = RegExp(r'^(\d{2}):(\d{2})$');

({int hour, int minute})? parseTimeParts(String time) {
  final match = _timeRegex.firstMatch(time.trim());
  if (match == null) return null;
  final hh = int.tryParse(match.group(1)!);
  final mm = int.tryParse(match.group(2)!);
  if (hh == null || mm == null || hh < 0 || hh > 23 || mm < 0 || mm > 59) {
    return null;
  }
  return (hour: hh, minute: mm);
}

int? parseTimeToMinutes(String time) {
  final parts = parseTimeParts(time);
  if (parts == null) return null;
  return parts.hour * 60 + parts.minute;
}

int getCurrentLocalMinutes([DateTime? now]) {
  final dt = now ?? DateTime.now();
  return dt.hour * 60 + dt.minute;
}

/// Returns true when the in-app daily reminder banner should appear on Beranda.
bool shouldShowDailyReminder({
  required bool enabled,
  required String reminderTime,
  required int currentMinutes,
  required String today,
  required String? dismissedDate,
  required Set<String> loggedDates,
}) {
  if (!enabled) return false;
  if (dismissedDate == today) return false;

  final targetMinutes = parseTimeToMinutes(reminderTime);
  if (targetMinutes == null || currentMinutes < targetMinutes) {
    return false;
  }

  return !loggedDates.contains(today);
}

/// Returns a positive duration (+1s buffer) until today's reminderTime,
/// or null if the time is invalid or has already passed today.
Duration? durationUntilReminderTime({
  required DateTime now,
  required String reminderTime,
}) {
  final parts = parseTimeParts(reminderTime);
  if (parts == null) return null;
  final target = DateTime(now.year, now.month, now.day, parts.hour, parts.minute);
  final diff = target.difference(now);
  if (diff <= Duration.zero) return null;
  return diff + const Duration(seconds: 1);
}

/// Computes the next local trigger DateTime for the daily reminder notification.
/// If already logged today or today's trigger has passed, schedules for tomorrow.
DateTime? computeNextReminderTrigger({
  required DateTime now,
  required String reminderTime,
  required bool isLoggedToday,
}) {
  final parts = parseTimeParts(reminderTime);
  if (parts == null) return null;
  final candidateToday = DateTime(
    now.year,
    now.month,
    now.day,
    parts.hour,
    parts.minute,
  );
  if (isLoggedToday || !candidateToday.isAfter(now)) {
    return DateTime(now.year, now.month, now.day + 1, parts.hour, parts.minute);
  }
  return candidateToday;
}
