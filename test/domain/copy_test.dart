import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  test('all mascot messages exist, are non-empty, and contain no em dash', () {
    for (final state in HomeStateKind.values) {
      final statusList = mascotMessages[state];
      expect(statusList, isNotNull);
      expect(statusList, isNotEmpty);
      for (final msg in statusList!) {
        expect(msg.trim(), isNotEmpty);
        expect(msg, isNot(contains('\u2014')));
      }

      final tapList = mascotTapMessages[state];
      expect(tapList, isNotNull);
      expect(tapList!.length, greaterThanOrEqualTo(2));
      for (final msg in tapList) {
        expect(msg.trim(), isNotEmpty);
        expect(msg, isNot(contains('\u2014')));
      }
    }

    for (final msg in mascotCheerTapMessages) {
      expect(msg.trim(), isNotEmpty);
      expect(msg, isNot(contains('\u2014')));
    }
  });

  test('includes user-revised sentences verbatim', () {
    expect(
      mascotMessages[HomeStateKind.over],
      contains('Lewat {overAmount} nih. Santai, besok kita atur ulang.'),
    );
    expect(
      mascotMessages[HomeStateKind.fresh],
      contains('Jatah hari ini masih utuh. Pakai buat yang paling kamu mau ya.'),
    );
    expect(
      mascotTapMessages[HomeStateKind.normal],
      contains('Mau kopi? Intip sisa jatah dulu ya.'),
    );
    expect(
      mascotTapMessages[HomeStateKind.fresh],
      contains('Mau kopi? Intip sisa jatah dulu ya.'),
    );
  });

  test('getMascotCopy replaces {overAmount} on over state', () {
    final msg = getMascotCopy(
      state: HomeStateKind.over,
      today: '2026-11-22',
      remainingToday: -15000,
    );
    expect(msg, contains('Rp 15rb'));
    expect(msg, isNot(contains('{overAmount}')));
  });

  test('getMascotTapCopy cycles without consecutive repeats', () {
    for (final state in HomeStateKind.values) {
      final first = getMascotTapCopy(state: state, tapIndex: 0);
      final second = getMascotTapCopy(state: state, tapIndex: 1);
      expect(second, isNot(first));
    }

    final cheer0 = getMascotTapCopy(
      state: HomeStateKind.normal,
      tapIndex: 0,
      isCelebrating: true,
    );
    final cheer1 = getMascotTapCopy(
      state: HomeStateKind.normal,
      tapIndex: 1,
      isCelebrating: true,
    );
    expect(cheer0, mascotCheerTapMessages[0]);
    expect(cheer1, mascotCheerTapMessages[1]);
    expect(cheer1, isNot(cheer0));
  });
}
