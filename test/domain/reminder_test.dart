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
}
