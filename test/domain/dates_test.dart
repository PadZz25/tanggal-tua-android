import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  group('dates domain functions', () {
    test('daysBetween across normal, month, and year boundaries', () {
      expect(daysBetween('2026-11-18', '2026-12-01'), 13);
      expect(daysBetween('2026-11-18', '2026-11-19'), 1);
      expect(daysBetween('2026-11-18', '2026-11-18'), 0);
      expect(daysBetween('2026-12-28', '2027-01-05'), 8);
    });

    test('addDays crosses month and year boundaries', () {
      expect(addDays('2026-11-18', -1), '2026-11-17');
      expect(addDays('2026-12-01', -1), '2026-11-30');
      expect(addDays('2026-12-31', 1), '2027-01-01');
    });

    test('formats Indonesian short dates and history headers', () {
      expect(formatShortDate('2026-12-01'), '1 Des');
      expect(formatShortDate('2026-11-18'), '18 Nov');
      expect(formatShortDate('2026-08-05'), '5 Agu');
      expect(formatHistoryDayHeader('2026-11-18', '2026-11-18'), 'Hari ini');
      expect(formatHistoryDayHeader('2026-11-17', '2026-11-18'), 'Kemarin');
      expect(formatHistoryDayHeader('2026-11-10', '2026-11-18'), 'Sel, 10 Nov');
      expect(formatWeekdayShortDate('2026-11-28'), 'Sabtu, 28 Nov');
      expect(formatDateRangeLabel('2026-11-16', '2026-11-22'), '16\u201322 Nov');
      expect(
        formatDateRangeLabel('2026-11-30', '2026-12-06'),
        '30 Nov\u20136 Des',
      );
    });

    test('defaultNextPayday chooses 1st of next month', () {
      expect(defaultNextPayday('2026-11-18'), '2026-12-01');
      expect(defaultNextPayday('2026-12-15'), '2027-01-01');
    });

    test('rollPayday monthly handles 30-day months, Feb leap/non-leap, and year boundary', () {
      const monthly1 = PaydaySchedule(paydayRepeat: PaydayRepeat.monthly, paydayDay: 1);
      expect(
        rollPayday('2026-11-18', '2026-12-01', monthly1),
        (nextPayday: '2026-12-01', rolled: false),
      );
      expect(
        rollPayday('2026-12-01', '2026-12-01', monthly1),
        (nextPayday: '2027-01-01', rolled: true),
      );

      const monthly31 = PaydaySchedule(paydayRepeat: PaydayRepeat.monthly, paydayDay: 31);
      expect(
        rollPayday('2026-03-31', '2026-03-31', monthly31),
        (nextPayday: '2026-04-30', rolled: true),
      );
      expect(
        rollPayday('2026-01-31', '2026-01-31', monthly31),
        (nextPayday: '2026-02-28', rolled: true),
      );
      expect(
        rollPayday('2024-01-31', '2024-01-31', monthly31),
        (nextPayday: '2024-02-29', rolled: true),
      );
    });

    test('getNextWeeklyPayday returns strictly after today (1..7 days) for all weekdays', () {
      expect(getIsoWeekday('2026-11-21'), 6);
      final expectedFromSaturday = <int, String>{
        1: '2026-11-23',
        2: '2026-11-24',
        3: '2026-11-25',
        4: '2026-11-26',
        5: '2026-11-27',
        6: '2026-11-28',
        7: '2026-11-22',
      };
      for (final entry in expectedFromSaturday.entries) {
        final next = getNextWeeklyPayday('2026-11-21', entry.key);
        expect(next, entry.value);
        final diff = daysBetween('2026-11-21', next);
        expect(diff, inInclusiveRange(1, 7));
      }

      expect(getNextWeeklyPayday('2026-11-20', 6), '2026-11-21');
      expect(getNextWeeklyPayday('2026-11-28', 6), '2026-12-05');
      expect(getNextWeeklyPayday('2024-02-27', 4), '2024-02-29');
      expect(getNextWeeklyPayday('2026-02-26', 1), '2026-03-02');
      expect(getNextWeeklyPayday('2026-12-31', 5), '2027-01-01');
      expect(getNextWeeklyPayday('2026-12-28', 1), '2027-01-04');
    });

    test('rollPayday weekly shifts +7 even after multiple missed weeks; none never rolls', () {
      const weeklySat = PaydaySchedule(
        paydayRepeat: PaydayRepeat.weekly,
        paydayWeekday: 6,
      );
      expect(
        rollPayday('2026-11-21', '2026-11-28', weeklySat),
        (nextPayday: '2026-11-28', rolled: false),
      );
      expect(
        rollPayday('2026-11-28', '2026-11-28', weeklySat),
        (nextPayday: '2026-12-05', rolled: true),
      );
      expect(
        rollPayday('2026-12-13', '2026-11-21', weeklySat),
        (nextPayday: '2026-12-19', rolled: true),
      );
      expect(
        rollPayday('2026-12-12', '2026-11-21', weeklySat),
        (nextPayday: '2026-12-19', rolled: true),
      );
      expect(
        rollPayday(
          '2026-12-01',
          '2026-11-28',
          const PaydaySchedule(paydayRepeat: PaydayRepeat.none),
        ),
        (nextPayday: '2026-11-28', rolled: false),
      );
    });

    test('formatLastBackupLabel handles null, invalid, today, and past dates', () {
      expect(formatLastBackupLabel(null, '2026-11-22'), 'Belum pernah');
      expect(formatLastBackupLabel('rusak', '2026-11-22'), 'Belum pernah');
      expect(
        formatLastBackupLabel('2026-11-22T09:00:00Z', '2026-11-22'),
        '22 Nov 2026 (hari ini)',
      );
      expect(
        formatLastBackupLabel('2026-11-12T09:00:00Z', '2026-11-22'),
        '12 Nov 2026 (10 hari lalu)',
      );
    });

    test('formatRelativeBackupAge handles null, invalid, today, future, and past dates', () {
      expect(formatRelativeBackupAge(null, '2026-11-22'), 'Belum pernah');
      expect(formatRelativeBackupAge('rusak', '2026-11-22'), 'Belum pernah');
      expect(
        formatRelativeBackupAge('2026-11-22T09:00:00Z', '2026-11-22'),
        'Hari ini',
      );
      expect(
        formatRelativeBackupAge('2026-11-25T09:00:00Z', '2026-11-22'),
        'Hari ini',
      );
      expect(
        formatRelativeBackupAge('2026-11-12T09:00:00Z', '2026-11-22'),
        '10 hari lalu',
      );
    });

    test('durationUntilNextMidnight targets 00:00:00.050 with 1s floor', () {
      final nearMidnight = DateTime(2026, 11, 22, 23, 59, 55);
      expect(
        durationUntilNextMidnight(nearMidnight),
        const Duration(seconds: 5, milliseconds: 50),
      );
      final almostMidnight = DateTime(2026, 11, 22, 23, 59, 59, 800);
      expect(
        durationUntilNextMidnight(almostMidnight),
        const Duration(seconds: 1),
      );
    });
  });
}
