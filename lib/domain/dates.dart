import 'models.dart';

const List<String> monthsShortId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

const List<String> monthsFullId = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const List<String> daysShortId = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

const List<String> daysFullId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String toDateString(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String todayDate([DateTime? now]) => toDateString(now ?? DateTime.now());

({int year, int month, int day}) parseDateParts(String dateStr) {
  final parts = dateStr.split('-');
  return (
    year: int.parse(parts[0]),
    month: int.parse(parts[1]),
    day: int.parse(parts[2]),
  );
}

DateTime dateFromString(String dateStr) {
  final parts = parseDateParts(dateStr);
  return DateTime(parts.year, parts.month, parts.day);
}

int daysInMonth(int year, int month1To12) =>
    DateTime.utc(year, month1To12 + 1, 0).day;

int daysBetween(String fromDate, String toDate) {
  final f = parseDateParts(fromDate);
  final t = parseDateParts(toDate);
  final utcFrom = DateTime.utc(f.year, f.month, f.day);
  final utcTo = DateTime.utc(t.year, t.month, t.day);
  return utcTo.difference(utcFrom).inDays;
}

String addDays(String dateStr, int deltaDays) {
  final p = parseDateParts(dateStr);
  final shifted = DateTime.utc(p.year, p.month, p.day + deltaDays);
  return toDateString(shifted);
}

String formatShortDate(String dateStr) {
  final p = parseDateParts(dateStr);
  final monthLabel = (p.month >= 1 && p.month <= 12)
      ? monthsShortId[p.month - 1]
      : '';
  return '${p.day} $monthLabel';
}

String formatHistoryDayHeader(String dateStr, String currentToday) {
  if (dateStr == currentToday) return 'Hari ini';
  if (dateStr == addDays(currentToday, -1)) return 'Kemarin';
  final p = parseDateParts(dateStr);
  final dt = DateTime.utc(p.year, p.month, p.day);
  final dayName = daysShortId[dt.weekday - 1];
  final monthName = monthsShortId[p.month - 1];
  return '$dayName, ${p.day} $monthName';
}

String defaultNextPayday(String currentToday) {
  final p = parseDateParts(currentToday);
  final nextMonth = p.month == 12 ? 1 : p.month + 1;
  final nextYear = p.month == 12 ? p.year + 1 : p.year;
  return '${nextYear.toString().padLeft(4, '0')}-${nextMonth.toString().padLeft(2, '0')}-01';
}

int getIsoWeekday(String dateStr) {
  final p = parseDateParts(dateStr);
  return DateTime.utc(p.year, p.month, p.day).weekday;
}

String getNextWeeklyPayday(String currentToday, int paydayWeekday) {
  final todayWeekday = getIsoWeekday(currentToday);
  final rawDelta = (paydayWeekday - todayWeekday + 7) % 7;
  // Today itself never counts as next payday, so same-weekday shifts +7 days.
  final deltaDays = rawDelta == 0 ? 7 : rawDelta;
  return addDays(currentToday, deltaDays);
}

String formatWeekdayShortDate(String dateStr) {
  final weekday = getIsoWeekday(dateStr);
  final fullName = daysFullId[weekday - 1];
  return '$fullName, ${formatShortDate(dateStr)}';
}

String formatDateRangeLabel(String start, String end) {
  final s = parseDateParts(start);
  final e = parseDateParts(end);
  if (s.month == e.month && s.year == e.year) {
    final monthLabel = monthsShortId[e.month - 1];
    return '${s.day}\u2013${e.day} $monthLabel';
  }
  return '${formatShortDate(start)}\u2013${formatShortDate(end)}';
}

({String nextPayday, bool rolled}) rollPayday(
  String currentToday,
  String nextPayday,
  PaydaySchedule schedule,
) {
  if (daysBetween(currentToday, nextPayday) > 0) {
    return (nextPayday: nextPayday, rolled: false);
  }

  if (schedule.paydayRepeat == PaydayRepeat.none) {
    return (nextPayday: nextPayday, rolled: false);
  }

  if (schedule.paydayRepeat == PaydayRepeat.weekly) {
    final w = schedule.paydayWeekday;
    final weekday = (w != null && w >= 1 && w <= 7) ? w : getIsoWeekday(nextPayday);
    return (
      nextPayday: getNextWeeklyPayday(currentToday, weekday),
      rolled: true,
    );
  }

  final paydayDay = schedule.paydayDay;
  if (paydayDay == null || paydayDay < 1 || paydayDay > 31) {
    return (nextPayday: nextPayday, rolled: false);
  }

  final p = parseDateParts(currentToday);
  String clampDate(int y, int m) {
    final maxDay = daysInMonth(y, m);
    final targetDay = paydayDay > maxDay ? maxDay : paydayDay;
    return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${targetDay.toString().padLeft(2, '0')}';
  }

  final candidateThisMonth = clampDate(p.year, p.month);
  if (daysBetween(currentToday, candidateThisMonth) > 0) {
    return (nextPayday: candidateThisMonth, rolled: true);
  }

  final nextMonth = p.month == 12 ? 1 : p.month + 1;
  final nextYear = p.month == 12 ? p.year + 1 : p.year;
  return (nextPayday: clampDate(nextYear, nextMonth), rolled: true);
}

final RegExp _isoDatePrefix = RegExp(r'^\d{4}-\d{2}-\d{2}$');

String formatLastBackupLabel(String? lastExportAt, String currentToday) {
  if (lastExportAt == null || lastExportAt.length < 10) {
    return 'Belum pernah';
  }
  final dateStr = lastExportAt.substring(0, 10);
  if (!_isoDatePrefix.hasMatch(dateStr)) {
    return 'Belum pernah';
  }
  final parts = parseDateParts(dateStr);
  final formatted = '${formatShortDate(dateStr)} ${parts.year}';
  final diff = daysBetween(dateStr, currentToday);
  if (diff <= 0) {
    return '$formatted (hari ini)';
  }
  return '$formatted ($diff hari lalu)';
}

String formatRelativeBackupAge(String? lastExportAt, String currentToday) {
  if (lastExportAt == null || lastExportAt.length < 10) {
    return 'Belum pernah';
  }
  final dateStr = lastExportAt.substring(0, 10);
  if (!_isoDatePrefix.hasMatch(dateStr)) {
    return 'Belum pernah';
  }
  final diff = daysBetween(dateStr, currentToday);
  if (diff <= 0) {
    return 'Hari ini';
  }
  return '$diff hari lalu';
}

Duration durationUntilNextMidnight(DateTime now) {
  final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 0, 50);
  final diff = nextMidnight.difference(now);
  return diff < const Duration(seconds: 1) ? const Duration(seconds: 1) : diff;
}
