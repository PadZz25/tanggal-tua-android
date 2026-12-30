import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/streak.dart';

TransactionRecord _tx({
  required String id,
  required TransactionType type,
  required String date,
  String? goalId,
}) {
  return TransactionRecord(
    id: id,
    type: type,
    amount: 15000,
    categoryId: type == TransactionType.adjustment ? null : 'cat-makan',
    goalId: goalId,
    note: 'tx-$id',
    date: date,
    occurredAt: '${date}T10:00:00Z',
    source: TransactionSource.quick,
    createdAt: '${date}T10:00:00Z',
    updatedAt: '${date}T10:00:00Z',
  );
}

void main() {
  const today = '2026-12-28';

  test('empty data returns zero streak and 14 unmarked days ending today', () {
    final summary = computeStreak(
      transactions: const [],
      dayMarks: const [],
      today: today,
    );

    expect(summary.currentStreak, 0);
    expect(summary.longestStreak, 0);
    expect(summary.isLoggedToday, isFalse);
    expect(summary.isPendingToday, isFalse);
    expect(summary.last14Days.length, 14);
    expect(summary.last14Days.first.date, addDays(today, -13));
    expect(summary.last14Days.last.date, today);
    expect(summary.last14Days.last.isToday, isTrue);
    expect(summary.last14Days.every((d) => !d.logged), isTrue);
  });

  test('counts expense, income, goal-linked tx, and no_spend; ignores adjustment', () {
    final summary = computeStreak(
      transactions: [
        _tx(id: '1', type: TransactionType.expense, date: addDays(today, -3)),
        _tx(id: '2', type: TransactionType.income, date: addDays(today, -2)),
        _tx(
          id: '3',
          type: TransactionType.expense,
          date: addDays(today, -1),
          goalId: 'goal-1',
        ),
        _tx(id: '4', type: TransactionType.adjustment, date: addDays(today, -4)),
      ],
      dayMarks: [
        DayMarkRecord(
          date: today,
          kind: 'no_spend',
          createdAt: '${today}T08:00:00Z',
        ),
        const DayMarkRecord(
          date: '2026-12-23',
          kind: 'other',
          createdAt: '2026-12-23T08:00:00Z',
        ),
      ],
      today: today,
    );

    expect(summary.currentStreak, 4);
    expect(summary.longestStreak, 4);
    expect(summary.isLoggedToday, isTrue);
    expect(summary.isPendingToday, isFalse);
    expect(
      summary.last14Days.where((d) => d.logged).map((d) => d.date).toList(),
      [
        addDays(today, -3),
        addDays(today, -2),
        addDays(today, -1),
        today,
      ],
    );
  });

  test('grace period keeps streak pending today and breaks after a missed full day', () {
    final pending = computeStreak(
      transactions: [
        _tx(id: '1', type: TransactionType.expense, date: addDays(today, -3)),
        _tx(id: '2', type: TransactionType.expense, date: addDays(today, -2)),
        _tx(id: '3', type: TransactionType.expense, date: addDays(today, -1)),
      ],
      dayMarks: const [],
      today: today,
    );
    expect(pending.currentStreak, 3);
    expect(pending.longestStreak, 3);
    expect(pending.isLoggedToday, isFalse);
    expect(pending.isPendingToday, isTrue);

    final broken = computeStreak(
      transactions: [
        _tx(id: '1', type: TransactionType.expense, date: addDays(today, -5)),
        _tx(id: '2', type: TransactionType.expense, date: addDays(today, -4)),
        _tx(id: '3', type: TransactionType.expense, date: addDays(today, -3)),
        _tx(id: '4', type: TransactionType.expense, date: addDays(today, -2)),
      ],
      dayMarks: const [],
      today: today,
    );
    expect(broken.currentStreak, 0);
    expect(broken.longestStreak, 4);
    expect(broken.isLoggedToday, isFalse);
    expect(broken.isPendingToday, isFalse);
  });

  test('ignores future dates when computing longestStreak', () {
    final summary = computeStreak(
      transactions: [
        _tx(id: '1', type: TransactionType.expense, date: today),
        _tx(id: '2', type: TransactionType.expense, date: addDays(today, 1)),
        _tx(id: '3', type: TransactionType.expense, date: addDays(today, 2)),
        _tx(id: '4', type: TransactionType.expense, date: addDays(today, 3)),
      ],
      dayMarks: const [],
      today: today,
    );

    expect(summary.currentStreak, 1);
    expect(summary.longestStreak, 1);
  });

  test('resolveStreakMilestone handles all thresholds, dedupe, and break reset', () {
    for (final m in [3, 7, 14, 30, 60, 100]) {
      final res = resolveStreakMilestone(
        prevStreak: m - 1,
        nextStreak: m,
        lastCelebratedStreak: 0,
      );
      expect(res.milestoneReached, m);
      expect(res.nextLastCelebratedStreak, m);
    }

    // Already celebrated -> no repeat while streak continues
    expect(
      resolveStreakMilestone(
        prevStreak: 3,
        nextStreak: 4,
        lastCelebratedStreak: 3,
      ),
      (milestoneReached: null, nextLastCelebratedStreak: 3),
    );
    expect(
      resolveStreakMilestone(
        prevStreak: 3,
        nextStreak: 3,
        lastCelebratedStreak: 3,
      ),
      (milestoneReached: null, nextLastCelebratedStreak: 3),
    );

    // Jumping over multiple milestones returns the highest one crossed
    expect(
      resolveStreakMilestone(
        prevStreak: 2,
        nextStreak: 8,
        lastCelebratedStreak: 0,
      ),
      (milestoneReached: 7, nextLastCelebratedStreak: 7),
    );

    // Reset baseline when streak previously broke (prevStreak < lastCelebratedStreak)
    expect(
      resolveStreakMilestone(
        prevStreak: 0,
        nextStreak: 3,
        lastCelebratedStreak: 7,
      ),
      (milestoneReached: 3, nextLastCelebratedStreak: 3),
    );

    // Non-increasing streak never triggers milestone and clamps baseline
    expect(
      resolveStreakMilestone(
        prevStreak: 5,
        nextStreak: 5,
        lastCelebratedStreak: 3,
      ),
      (milestoneReached: null, nextLastCelebratedStreak: 3),
    );
    expect(
      resolveStreakMilestone(
        prevStreak: 5,
        nextStreak: 2,
        lastCelebratedStreak: 7,
      ),
      (milestoneReached: null, nextLastCelebratedStreak: 2),
    );
  });

  test('copy helpers match expected Indonesian phrasing', () {
    final day1 = getFirstLogTodayCopy(today, 1);
    expect(
      [
        'Tercatat! Langkah pertama hari ini.',
        'Sip, catatan hari ke-1 tersimpan.',
      ],
      contains(day1),
    );

    final day4 = getFirstLogTodayCopy(today, 4);
    expect(
      [
        'Tercatat! Hari ke-4 berturut-turut.',
        'Mantap! Sudah 4 hari berturut-turut.',
      ],
      contains(day4),
    );

    final milestone = getMilestoneCelebrationCopy(7);
    expect(milestone.heroMessage, 'Keren! Streak 7 hari berturut-turut terjaga.');
    expect(milestone.toastMessage, 'Keren! Streak 7 hari berturut-turut.');

    expect(
      getBrokenStreakCopy(12),
      'Streak terpanjangmu 12 hari. Mulai lagi hari ini?',
    );
  });

  test('canShowMascotCelebration suppresses on wrong date or urgent hero states', () {
    const celeb = MascotCelebration(
      mood: MascotMood.smile,
      message: 'Keren! Streak 3 hari berturut-turut terjaga.',
      date: today,
    );

    expect(
      canShowMascotCelebration(
        celebration: null,
        homeState: HomeStateKind.normal,
        today: today,
      ),
      isFalse,
    );
    expect(
      canShowMascotCelebration(
        celebration: celeb,
        homeState: HomeStateKind.normal,
        today: addDays(today, 1),
      ),
      isFalse,
    );
    for (final state in [
      HomeStateKind.normal,
      HomeStateKind.fresh,
      HomeStateKind.tanggalTua,
    ]) {
      expect(
        canShowMascotCelebration(
          celebration: celeb,
          homeState: state,
          today: today,
        ),
        isTrue,
      );
    }
    for (final state in [
      HomeStateKind.over,
      HomeStateKind.broke,
      HomeStateKind.paydayNeeded,
    ]) {
      expect(
        canShowMascotCelebration(
          celebration: celeb,
          homeState: state,
          today: today,
        ),
        isFalse,
      );
    }
  });
}
