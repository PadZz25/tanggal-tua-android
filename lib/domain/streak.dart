import 'dates.dart';
import 'models.dart';

const List<int> streakMilestones = [3, 7, 14, 30, 60, 100];

class StreakDayPoint {
  const StreakDayPoint({
    required this.date,
    required this.logged,
    required this.isToday,
  });

  final String date;
  final bool logged;
  final bool isToday;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StreakDayPoint &&
          date == other.date &&
          logged == other.logged &&
          isToday == other.isToday;

  @override
  int get hashCode => Object.hash(date, logged, isToday);
}

class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.isLoggedToday,
    required this.isPendingToday,
    required this.last14Days,
  });

  final int currentStreak;
  final int longestStreak;
  final bool isLoggedToday;
  final bool isPendingToday;
  final List<StreakDayPoint> last14Days;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! StreakSummary ||
        currentStreak != other.currentStreak ||
        longestStreak != other.longestStreak ||
        isLoggedToday != other.isLoggedToday ||
        isPendingToday != other.isPendingToday ||
        last14Days.length != other.last14Days.length) {
      return false;
    }
    for (var i = 0; i < last14Days.length; i++) {
      if (last14Days[i] != other.last14Days[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    currentStreak,
    longestStreak,
    isLoggedToday,
    isPendingToday,
    Object.hashAll(last14Days),
  );
}

class MascotCelebration {
  const MascotCelebration({
    required this.mood,
    required this.message,
    required this.date,
  });

  final MascotMood mood;
  final String message;
  final String date;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MascotCelebration &&
          mood == other.mood &&
          message == other.message &&
          date == other.date;

  @override
  int get hashCode => Object.hash(mood, message, date);
}

Set<String> collectLoggedDates(
  Iterable<TransactionRecord> transactions,
  Iterable<DayMarkRecord> dayMarks,
) {
  final logged = <String>{};

  for (final tx in transactions) {
    if (tx.type == TransactionType.expense ||
        tx.type == TransactionType.income) {
      logged.add(tx.date);
    }
  }

  for (final mark in dayMarks) {
    if (mark.kind == 'no_spend') {
      logged.add(mark.date);
    }
  }

  return logged;
}

StreakSummary computeStreakFromDates({
  required Set<String> loggedDates,
  required String today,
}) {
  final isLoggedToday = loggedDates.contains(today);
  final yesterday = addDays(today, -1);
  final isPendingToday = !isLoggedToday && loggedDates.contains(yesterday);

  var currentStreak = 0;
  String? cursor = isLoggedToday
      ? today
      : (isPendingToday ? yesterday : null);
  while (cursor != null && loggedDates.contains(cursor)) {
    currentStreak += 1;
    cursor = addDays(cursor, -1);
  }

  // Only consider dates <= today so stray future marks never count.
  final sortedDates =
      loggedDates.where((d) => d.compareTo(today) <= 0).toList()..sort();

  var longestStreak = 0;
  var run = 0;
  String? prevDate;
  for (final d in sortedDates) {
    if (prevDate != null && addDays(prevDate, 1) == d) {
      run += 1;
    } else {
      run = 1;
    }
    if (run > longestStreak) {
      longestStreak = run;
    }
    prevDate = d;
  }

  final last14Days = <StreakDayPoint>[];
  for (var offset = -13; offset <= 0; offset++) {
    final date = addDays(today, offset);
    last14Days.add(
      StreakDayPoint(
        date: date,
        logged: loggedDates.contains(date),
        isToday: date == today,
      ),
    );
  }

  return StreakSummary(
    currentStreak: currentStreak,
    longestStreak: longestStreak,
    isLoggedToday: isLoggedToday,
    isPendingToday: isPendingToday,
    last14Days: last14Days,
  );
}

StreakSummary computeStreak({
  required Iterable<TransactionRecord> transactions,
  required Iterable<DayMarkRecord> dayMarks,
  required String today,
}) {
  return computeStreakFromDates(
    loggedDates: collectLoggedDates(transactions, dayMarks),
    today: today,
  );
}

({int? milestoneReached, int nextLastCelebratedStreak}) resolveStreakMilestone({
  required int prevStreak,
  required int nextStreak,
  required int lastCelebratedStreak,
}) {
  // Reset baseline to current streak if streak broke earlier.
  final effectiveBaseline = prevStreak < lastCelebratedStreak
      ? prevStreak
      : lastCelebratedStreak;

  if (nextStreak <= prevStreak) {
    return (
      milestoneReached: null,
      nextLastCelebratedStreak: effectiveBaseline < nextStreak
          ? effectiveBaseline
          : nextStreak,
    );
  }

  int? highest;
  for (final m in streakMilestones) {
    if (m <= nextStreak && m > effectiveBaseline) {
      highest = m;
    }
  }

  if (highest != null) {
    return (
      milestoneReached: highest,
      nextLastCelebratedStreak: highest,
    );
  }

  return (
    milestoneReached: null,
    nextLastCelebratedStreak: effectiveBaseline,
  );
}

int _hashDate(String dateStr) {
  var hash = 0;
  for (var i = 0; i < dateStr.length; i++) {
    hash = ((hash * 31) + dateStr.codeUnitAt(i)) & 0xffffffff;
  }
  return hash;
}

String getFirstLogTodayCopy(String today, int currentStreak) {
  if (currentStreak <= 1) {
    const starters = [
      'Tercatat! Langkah pertama hari ini.',
      'Sip, catatan hari ke-1 tersimpan.',
    ];
    return starters[_hashDate(today) % starters.length];
  }

  final multiDay = [
    'Tercatat! Hari ke-$currentStreak berturut-turut.',
    'Mantap! Sudah $currentStreak hari berturut-turut.',
  ];
  return multiDay[_hashDate(today) % multiDay.length];
}

({String heroMessage, String toastMessage}) getMilestoneCelebrationCopy(
  int milestone,
) {
  return (
    heroMessage: 'Keren! Streak $milestone hari berturut-turut terjaga.',
    toastMessage: 'Keren! Streak $milestone hari berturut-turut.',
  );
}

String getBrokenStreakCopy(int longestStreak) {
  return 'Streak terpanjangmu $longestStreak hari. Mulai lagi hari ini?';
}

bool canShowMascotCelebration({
  required MascotCelebration? celebration,
  required HomeStateKind homeState,
  required String today,
}) {
  if (celebration == null || celebration.date != today) return false;
  return homeState != HomeStateKind.over &&
      homeState != HomeStateKind.broke &&
      homeState != HomeStateKind.paydayNeeded;
}
