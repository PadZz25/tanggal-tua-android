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

/// All notification IDs owned by the daily reminder scheduler.
/// - `1001..1007`: weekly repeating slots keyed by ISO weekday (`1000 + weekday`).
/// - `1011..1014`: one-shot catch-up backups for `+7..+28` days when today is skipped.
const List<int> allDailyReminderNotificationIds = [
  1001,
  1002,
  1003,
  1004,
  1005,
  1006,
  1007,
  1011,
  1012,
  1013,
  1014,
];

class ReminderScheduleSlot {
  const ReminderScheduleSlot({
    required this.id,
    required this.scheduledAt,
    required this.repeatWeekly,
  });

  final int id;
  final DateTime scheduledAt;
  final bool repeatWeekly;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderScheduleSlot &&
          id == other.id &&
          scheduledAt == other.scheduledAt &&
          repeatWeekly == other.repeatWeekly;

  @override
  int get hashCode => Object.hash(id, scheduledAt, repeatWeekly);
}

/// Computes weekday-slot notification schedules for `flutter_local_notifications`.
/// Avoids `DateTimeComponents.time`, which snaps a future tomorrow trigger back
/// to today when today's wall-clock time has not yet passed.
List<ReminderScheduleSlot> computeDailyReminderSlots({
  required DateTime now,
  required String reminderTime,
  required bool isLoggedToday,
}) {
  final parts = parseTimeParts(reminderTime);
  if (parts == null) return const [];

  final candidateToday = DateTime(
    now.year,
    now.month,
    now.day,
    parts.hour,
    parts.minute,
  );
  final skipTodaySlot = isLoggedToday && !now.isAfter(candidateToday);
  final slots = <ReminderScheduleSlot>[];

  if (!skipTodaySlot) {
    for (var offset = 0; offset < 7; offset++) {
      var day = DateTime(
        now.year,
        now.month,
        now.day + offset,
        parts.hour,
        parts.minute,
      );
      if (!day.isAfter(now)) {
        day = DateTime(
          now.year,
          now.month,
          now.day + offset + 7,
          parts.hour,
          parts.minute,
        );
      }
      slots.add(
        ReminderScheduleSlot(
          id: 1000 + day.weekday,
          scheduledAt: day,
          repeatWeekly: true,
        ),
      );
    }
    return slots;
  }

  // Skip today cleanly: keep the other 6 weekdays repeating forever,
  // and schedule 4 weekly one-shot catch-ups for today's weekday (+7..+28 days).
  for (var offset = 1; offset < 7; offset++) {
    final day = DateTime(
      now.year,
      now.month,
      now.day + offset,
      parts.hour,
      parts.minute,
    );
    slots.add(
      ReminderScheduleSlot(
        id: 1000 + day.weekday,
        scheduledAt: day,
        repeatWeekly: true,
      ),
    );
  }
  for (var week = 1; week <= 4; week++) {
    final day = DateTime(
      now.year,
      now.month,
      now.day + week * 7,
      parts.hour,
      parts.minute,
    );
    slots.add(
      ReminderScheduleSlot(
        id: 1010 + week,
        scheduledAt: day,
        repeatWeekly: false,
      ),
    );
  }
  return slots;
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

/// Returns a concise one-line caption matching the earliest actual alarm slot.
String? formatNextReminderCaption({
  required DateTime now,
  required String reminderTime,
  required bool isLoggedToday,
}) {
  final slots = computeDailyReminderSlots(
    now: now,
    reminderTime: reminderTime,
    isLoggedToday: isLoggedToday,
  );
  if (slots.isEmpty) return null;

  var earliest = slots.first.scheduledAt;
  for (final slot in slots.skip(1)) {
    if (slot.scheduledAt.isBefore(earliest)) {
      earliest = slot.scheduledAt;
    }
  }

  final nowDay = DateTime(now.year, now.month, now.day);
  final earliestDay = DateTime(earliest.year, earliest.month, earliest.day);
  final diffDays = earliestDay.difference(nowDay).inDays;
  final hh = earliest.hour.toString().padLeft(2, '0');
  final mm = earliest.minute.toString().padLeft(2, '0');
  final dayLabel = diffDays <= 0 ? 'hari ini' : 'besok';
  return 'Berikutnya: $dayLabel sekitar $hh:$mm';
}
