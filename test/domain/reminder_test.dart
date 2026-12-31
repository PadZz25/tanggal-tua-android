import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/reminder.dart';

void main() {
  test('parseTimeParts and parseTimeToMinutes validate HH:mm bounds', () {
    expect(parseTimeParts('00:00'), (hour: 0, minute: 0));
    expect(parseTimeParts('23:59'), (hour: 23, minute: 59));
    expect(parseTimeToMinutes('20:30'), 1230);
    expect(parseTimeParts('24:00'), isNull);
    expect(parseTimeParts('12:60'), isNull);
    expect(parseTimeParts('8:00'), isNull);
    expect(parseTimeParts('invalid'), isNull);
  });

  test('shouldShowDailyReminder respects enabled, dismissed, time, and loggedDates', () {
    expect(
      shouldShowDailyReminder(
        enabled: false,
        reminderTime: '20:00',
        currentMinutes: 21 * 60,
        today: '2026-12-31',
        dismissedDate: null,
        loggedDates: const {},
      ),
      isFalse,
    );
    expect(
      shouldShowDailyReminder(
        enabled: true,
        reminderTime: '20:00',
        currentMinutes: 21 * 60,
        today: '2026-12-31',
        dismissedDate: '2026-12-31',
        loggedDates: const {},
      ),
      isFalse,
    );
    expect(
      shouldShowDailyReminder(
        enabled: true,
        reminderTime: '20:00',
        currentMinutes: 19 * 60 + 59,
        today: '2026-12-31',
        dismissedDate: null,
        loggedDates: const {},
      ),
      isFalse,
    );
    expect(
      shouldShowDailyReminder(
        enabled: true,
        reminderTime: '20:00',
        currentMinutes: 20 * 60,
        today: '2026-12-31',
        dismissedDate: null,
        loggedDates: const {'2026-12-31'},
      ),
      isFalse,
    );
    expect(
      shouldShowDailyReminder(
        enabled: true,
        reminderTime: '20:00',
        currentMinutes: 20 * 60,
        today: '2026-12-31',
        dismissedDate: '2026-12-30',
        loggedDates: const {'2026-12-30'},
      ),
      isTrue,
    );
  });

  test('durationUntilReminderTime and computeNextReminderTrigger handle today vs tomorrow', () {
    final before = DateTime(2026, 12, 31, 19, 30);
    expect(
      durationUntilReminderTime(now: before, reminderTime: '20:00'),
      const Duration(minutes: 30, seconds: 1),
    );
    expect(
      computeNextReminderTrigger(
        now: before,
        reminderTime: '20:00',
        isLoggedToday: false,
      ),
      DateTime(2026, 12, 31, 20, 0),
    );
    expect(
      computeNextReminderTrigger(
        now: before,
        reminderTime: '20:00',
        isLoggedToday: true,
      ),
      DateTime(2027, 1, 1, 20, 0),
    );

    final exact = DateTime(2026, 12, 31, 20, 0);
    expect(durationUntilReminderTime(now: exact, reminderTime: '20:00'), isNull);
    expect(
      computeNextReminderTrigger(
        now: exact,
        reminderTime: '20:00',
        isLoggedToday: false,
      ),
      DateTime(2027, 1, 1, 20, 0),
    );
    expect(
      computeNextReminderTrigger(
        now: exact,
        reminderTime: '99:99',
        isLoggedToday: false,
      ),
      isNull,
    );
  });

  test('computeDailyReminderSlots handles unlogged, logged today, after time, and invalid', () {
    // 2026-12-31 is Thursday (weekday == 4)
    final before = DateTime(2026, 12, 31, 10, 0);

    // Unlogged before time: 7 weekly slots including today (id 1004).
    final unloggedSlots = computeDailyReminderSlots(
      now: before,
      reminderTime: '20:00',
      isLoggedToday: false,
    );
    expect(unloggedSlots.length, 7);
    expect(unloggedSlots.every((s) => s.repeatWeekly), isTrue);
    expect(
      unloggedSlots.firstWhere((s) => s.id == 1004).scheduledAt,
      DateTime(2026, 12, 31, 20, 0),
    );

    // Logged before time: 6 weekly slots (no today 1004) + 4 one-shot backups (+7..+28d).
    final loggedSlots = computeDailyReminderSlots(
      now: before,
      reminderTime: '20:00',
      isLoggedToday: true,
    );
    expect(loggedSlots.length, 10);
    expect(loggedSlots.where((s) => s.repeatWeekly).length, 6);
    expect(loggedSlots.any((s) => s.id == 1004), isFalse);
    final backups = loggedSlots.where((s) => !s.repeatWeekly).toList();
    expect(backups.length, 4);
    expect(backups.first.id, 1011);
    expect(backups.first.scheduledAt, DateTime(2027, 1, 7, 20, 0));
    expect(backups.last.id, 1014);
    expect(backups.last.scheduledAt, DateTime(2027, 1, 28, 20, 0));

    // After time (even unlogged): 7 weekly slots, today's weekday shifted to +7d.
    final after = DateTime(2026, 12, 31, 21, 0);
    final afterSlots = computeDailyReminderSlots(
      now: after,
      reminderTime: '20:00',
      isLoggedToday: false,
    );
    expect(afterSlots.length, 7);
    expect(
      afterSlots.firstWhere((s) => s.id == 1004).scheduledAt,
      DateTime(2027, 1, 7, 20, 0),
    );
    expect(
      afterSlots.firstWhere((s) => s.id == 1005).scheduledAt,
      DateTime(2027, 1, 1, 20, 0),
    );

    // Invalid time -> empty.
    expect(
      computeDailyReminderSlots(
        now: before,
        reminderTime: 'bad',
        isLoggedToday: false,
      ),
      isEmpty,
    );
  });

  test('formatNextReminderCaption reflects earliest actual scheduled alarm', () {
    final morning = DateTime(2026, 12, 31, 10, 0);
    expect(
      formatNextReminderCaption(
        now: morning,
        reminderTime: '20:00',
        isLoggedToday: false,
      ),
      'Berikutnya: hari ini sekitar 20:00',
    );
    expect(
      formatNextReminderCaption(
        now: morning,
        reminderTime: '20:00',
        isLoggedToday: true,
      ),
      'Berikutnya: besok sekitar 20:00',
    );

    final exact = DateTime(2026, 12, 31, 20, 0);
    expect(
      formatNextReminderCaption(
        now: exact,
        reminderTime: '20:00',
        isLoggedToday: false,
      ),
      'Berikutnya: besok sekitar 20:00',
    );

    final night = DateTime(2026, 12, 31, 21, 5);
    expect(
      formatNextReminderCaption(
        now: night,
        reminderTime: '20:00',
        isLoggedToday: false,
      ),
      'Berikutnya: besok sekitar 20:00',
    );

    expect(
      formatNextReminderCaption(
        now: morning,
        reminderTime: 'invalid',
        isLoggedToday: false,
      ),
      isNull,
    );
  });
}
