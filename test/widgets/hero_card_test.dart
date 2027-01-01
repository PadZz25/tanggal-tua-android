import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/domain/allowance.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/streak.dart';
import 'package:tanggaltua/features/home/hero_card.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/mascot.dart';

Widget _wrap(
  Widget child, {
  bool disableAnimations = false,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: brightness == Brightness.dark ? appDarkTheme : appLightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  const today = '2026-11-22';
  const nextPayday = '2026-12-01';

  testWidgets('normal state stays compact until tapped to reveal details', (
    tester,
  ) async {
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 764000,
      spentToday: 35000,
      tanggalTuaThreshold: 30000,
    );
    expect(state.state, HomeStateKind.normal);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Jatah hari ini'), findsOneWidget);
    expect(find.text('Rp 53,8rb'), findsOneWidget);
    expect(find.text('Sisa uang Rp 764.000 · 9 hari lagi'), findsOneWidget);
    expect(find.byType(RecehMascot), findsOneWidget);
    expect(find.text('Jatah awal Rp 88,8rb · Terpakai Rp 35rb'), findsNothing);
    expect(find.text('Kiriman 1 Des'), findsNothing);

    await tester.tap(find.text('Rp 53,8rb'));
    await tester.pumpAndSettle();
    expect(find.text('Jatah awal Rp 88,8rb · Terpakai Rp 35rb'), findsOneWidget);
    expect(find.text('Kiriman 1 Des'), findsOneWidget);

    await tester.tap(find.text('Rp 53,8rb'));
    await tester.pumpAndSettle();
    expect(find.text('Jatah awal Rp 88,8rb · Terpakai Rp 35rb'), findsNothing);
    expect(find.text('Kiriman 1 Des'), findsNothing);
  });

  testWidgets('fresh state shows full daily allowance and zero spent on expand', (
    tester,
  ) async {
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 799000,
      spentToday: 0,
      tanggalTuaThreshold: 30000,
    );
    expect(state.state, HomeStateKind.fresh);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Jatah hari ini'), findsOneWidget);
    expect(find.text('Rp 88,8rb'), findsOneWidget);
    expect(
      find.text(getMascotCopy(state: HomeStateKind.fresh, today: today)),
      findsOneWidget,
    );

    await tester.tap(find.text('Rp 88,8rb'));
    await tester.pumpAndSettle();
    expect(find.text('Jatah awal Rp 88,8rb · Terpakai Rp 0'), findsOneWidget);
  });

  testWidgets('tanggalTua replaces left label with yellow pill and shows payday on expand', (
    tester,
  ) async {
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 349000,
      spentToday: 35000,
      tanggalTuaThreshold: 50000,
    );
    expect(state.state, HomeStateKind.tanggalTua);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Mode Tanggal Tua'), findsOneWidget);
    expect(find.text('Jatah hari ini'), findsNothing);
    expect(find.text('Sisa uang Rp 349.000 · 9 hari lagi'), findsOneWidget);
    expect(find.text('Kiriman 1 Des'), findsNothing);

    await tester.tap(find.text('Mode Tanggal Tua'));
    await tester.pumpAndSettle();
    expect(find.text('Kiriman 1 Des'), findsOneWidget);
  });

  testWidgets('over state keeps Jatah hari ini label and negative amount', (
    tester,
  ) async {
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 100000,
      spentToday: 50000,
      tanggalTuaThreshold: 30000,
    );
    expect(state.state, HomeStateKind.over);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Jatah hari ini'), findsOneWidget);
    expect(find.text('Lewat jatah hari ini'), findsNothing);
    expect(find.text('−Rp 33,3rb'), findsOneWidget);
  });

  testWidgets('broke state shows Rp 0, no dari jatah line, and income CTA', (
    tester,
  ) async {
    var tappedIncome = 0;
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: -286000,
      spentToday: 35000,
      tanggalTuaThreshold: 30000,
    );
    expect(state.state, HomeStateKind.broke);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () => tappedIncome++,
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Jatah hari ini'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Sisa uang −Rp 286.000 · 9 hari lagi'), findsOneWidget);
    expect(find.textContaining('Jatah awal'), findsNothing);
    expect(find.text('Catat pemasukan'), findsOneWidget);

    await tester.tap(find.text('Catat pemasukan'));
    expect(tappedIncome, 1);
  });

  testWidgets('paydayNeeded orders primary payday CTA first and bubble last', (
    tester,
  ) async {
    var tappedPayday = 0;
    var tappedIncome = 0;
    final state = getHomeState(
      today: today,
      nextPayday: today,
      currentBalance: 764000,
      spentToday: 0,
      tanggalTuaThreshold: 30000,
    );
    expect(state.state, HomeStateKind.paydayNeeded);

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: today,
          today: today,
          onRecordIncome: () => tappedIncome++,
          onEditPayday: () => tappedPayday++,
        ),
      ),
    );

    expect(find.text('Sisa uang'), findsOneWidget);
    expect(find.text('Rp 764.000'), findsOneWidget);
    expect(
      find.text(
        'Tanggal kiriman sudah tiba atau lewat. Atur tanggal berikutnya agar jatah harianmu terhitung lagi.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('hari lagi'), findsNothing);

    final paydayRect = tester.getRect(find.text('Atur kiriman berikutnya'));
    final incomeRect = tester.getRect(find.text('Catat pemasukan'));
    final mascotRect = tester.getRect(find.byType(RecehMascot));
    expect(paydayRect.top, lessThanOrEqualTo(incomeRect.top));
    expect(mascotRect.top, greaterThan(paydayRect.bottom));

    await tester.tap(find.text('Atur kiriman berikutnya'));
    await tester.tap(find.text('Catat pemasukan'));
    expect(tappedPayday, 1);
    expect(tappedIncome, 1);
  });

  testWidgets('payday banner sits inside HeroCard and triggers callbacks', (
    tester,
  ) async {
    var dismissed = 0;
    var recorded = 0;
    final state = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 764000,
      spentToday: 35000,
      tanggalTuaThreshold: 30000,
    );

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: state,
          nextPayday: nextPayday,
          today: today,
          showPaydayBanner: true,
          onDismissPaydayBanner: () => dismissed++,
          onRecordIncome: () => recorded++,
          onEditPayday: () {},
        ),
      ),
    );

    expect(find.text('Kiriman sudah masuk? Catat'), findsOneWidget);
    await tester.tap(find.text('Catat'));
    expect(dismissed, 1);
    expect(recorded, 1);

    await tester.tap(find.text('Nanti'));
    expect(dismissed, 2);
  });

  testWidgets(
    'count-up animation always lands on exact final value across rapid updates',
    (tester) async {
      HomeStateResult makeState(int remaining) => HomeStateResult(
        state: HomeStateKind.normal,
        mood: MascotMood.smile,
        daysLeft: 9,
        currentBalance: 700000,
        spentToday: 100000 - remaining,
        dailyAllowance: 100000,
        remainingToday: remaining,
        usedRatio: (100000 - remaining) / 100000,
      );

      Widget buildCard(int remaining) => _wrap(
        HeroCard(
          state: makeState(remaining),
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
      );

      await tester.pumpWidget(buildCard(100000));
      expect(find.text('Rp 100rb'), findsOneWidget);

      await tester.pumpWidget(buildCard(80000));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.pumpWidget(buildCard(65000));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.pumpWidget(buildCard(42300));
      await tester.pump(const Duration(milliseconds: 420));

      expect(find.text('Rp 42,3rb'), findsOneWidget);
    },
  );

  testWidgets('count-up snaps instantly when disableAnimations is true', (
    tester,
  ) async {
    HomeStateResult makeState(int remaining) => HomeStateResult(
      state: HomeStateKind.normal,
      mood: MascotMood.smile,
      daysLeft: 9,
      currentBalance: 700000,
      spentToday: 100000 - remaining,
      dailyAllowance: 100000,
      remainingToday: remaining,
      usedRatio: (100000 - remaining) / 100000,
    );

    Widget buildCard(int remaining) => _wrap(
      HeroCard(
        state: makeState(remaining),
        nextPayday: nextPayday,
        today: today,
        onRecordIncome: () {},
        onEditPayday: () {},
      ),
      disableAnimations: true,
    );

    await tester.pumpWidget(buildCard(100000));
    await tester.pumpWidget(buildCard(42300));
    await tester.pump();

    expect(find.text('Rp 42,3rb'), findsOneWidget);
  });

  testWidgets(
    'MascotCelebration shows cheer on normal, suppresses on wrong date or urgent states',
    (tester) async {
      const celebration = MascotCelebration(
        mood: MascotMood.cheer,
        message: 'Keren! Streak 3 hari berturut-turut terjaga.',
        date: today,
      );

      final normalState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 764000,
        spentToday: 35000,
        tanggalTuaThreshold: 30000,
      );
      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: normalState,
            celebration: celebration,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsOneWidget,
      );
      expect(tester.widget<RecehMascot>(find.byType(RecehMascot)).mood, MascotMood.cheer);

      // Wrong date suppresses celebration
      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: normalState,
            celebration: MascotCelebration(
              mood: MascotMood.cheer,
              message: celebration.message,
              date: addDays(today, -1),
            ),
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text(celebration.message), findsNothing);
      expect(
        tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
        normalState.mood,
      );

      // Urgent states suppress celebration
      final overState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 100000,
        spentToday: 50000,
        tanggalTuaThreshold: 30000,
      );
      final brokeState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: -10000,
        spentToday: 20000,
        tanggalTuaThreshold: 30000,
      );
      final paydayState = getHomeState(
        today: today,
        nextPayday: today,
        currentBalance: 500000,
        spentToday: 0,
        tanggalTuaThreshold: 30000,
      );

      for (final urgent in [overState, brokeState, paydayState]) {
        await tester.pumpWidget(
          _wrap(
            HeroCard(
              state: urgent,
              celebration: celebration,
              nextPayday: urgent == paydayState ? today : nextPayday,
              today: today,
              onRecordIncome: () {},
              onEditPayday: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text(celebration.message), findsNothing);
        expect(
          tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
          urgent.mood,
        );
      }
    },
  );

  testWidgets(
    'tapping mascot bubble cycles copy, shows wink briefly, clears on state change, keeps cheer on celebration',
    (tester) async {
      final normalState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 764000,
        spentToday: 35000,
        tanggalTuaThreshold: 30000,
      );
      final overState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 100000,
        spentToday: 50000,
        tanggalTuaThreshold: 30000,
      );

      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: normalState,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );

      final normalCopy = getMascotCopy(
        state: HomeStateKind.normal,
        today: today,
        remainingToday: normalState.remainingToday,
      );
      expect(find.text(normalCopy), findsOneWidget);

      // Tap 1 -> wink + tap copy 0
      await tester.tap(find.text(normalCopy));
      await tester.pump();
      expect(
        tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
        MascotMood.wink,
      );
      expect(find.text(mascotTapMessages[HomeStateKind.normal]![0]), findsOneWidget);

      // Tap 2 -> tap copy 1 (no immediate repeat)
      await tester.tap(find.text(mascotTapMessages[HomeStateKind.normal]![0]));
      await tester.pump();
      expect(find.text(mascotTapMessages[HomeStateKind.normal]![1]), findsOneWidget);

      // After 1.3s wink reverts to smile while copy stays
      await tester.pump(const Duration(milliseconds: 1300));
      expect(
        tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
        MascotMood.smile,
      );
      expect(find.text(mascotTapMessages[HomeStateKind.normal]![1]), findsOneWidget);

      // After 3.4s more (4.7s total) copy reverts to normal
      await tester.pump(const Duration(milliseconds: 3400));
      expect(find.text(normalCopy), findsOneWidget);

      // State change clears active tap message immediately
      await tester.tap(find.text(normalCopy));
      await tester.pump();
      expect(find.text(mascotTapMessages[HomeStateKind.normal]![2]), findsOneWidget);
      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: overState,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );
      await tester.pump();
      expect(find.text(mascotTapMessages[HomeStateKind.normal]![2]), findsNothing);
      expect(
        tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
        overState.mood,
      );

      // Celebration tap keeps cheer mood and uses cheer copy (Decision 3 Opsi A)
      const celebration = MascotCelebration(
        mood: MascotMood.cheer,
        message: 'Keren! Streak 3 hari berturut-turut terjaga.',
        date: today,
      );
      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: normalState,
            celebration: celebration,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );
      await tester.tap(find.text(celebration.message));
      await tester.pump();
      expect(
        tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
        MascotMood.cheer,
      );
      expect(find.text(mascotCheerTapMessages[1]), findsOneWidget);
    },
  );

  testWidgets('tapping mascot bubble still updates copy and wink with disableAnimations', (
    tester,
  ) async {
    final normalState = getHomeState(
      today: today,
      nextPayday: nextPayday,
      currentBalance: 764000,
      spentToday: 35000,
      tanggalTuaThreshold: 30000,
    );
    final normalCopy = getMascotCopy(
      state: HomeStateKind.normal,
      today: today,
      remainingToday: normalState.remainingToday,
    );

    await tester.pumpWidget(
      _wrap(
        HeroCard(
          state: normalState,
          nextPayday: nextPayday,
          today: today,
          onRecordIncome: () {},
          onEditPayday: () {},
        ),
        disableAnimations: true,
      ),
    );

    await tester.tap(find.text(normalCopy));
    await tester.pump();
    expect(
      tester.widget<RecehMascot>(find.byType(RecehMascot)).mood,
      MascotMood.wink,
    );
    expect(find.text(mascotTapMessages[HomeStateKind.normal]![0]), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('mascot bubble semantics exposes tap action and hint', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final normalState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 764000,
        spentToday: 35000,
        tanggalTuaThreshold: 30000,
      );
      final normalCopy = getMascotCopy(
        state: HomeStateKind.normal,
        today: today,
        remainingToday: normalState.remainingToday,
      );

      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: normalState,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
        ),
      );

      final bubbleNode = tester.getSemantics(find.text(normalCopy));
      expect(
        bubbleNode.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(bubbleNode.hint, 'Ketuk untuk menyapa maskot Receh');
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'Receh bubble grows downward at 1.3x keeping mascot top-anchored, never toggles hero, and respects disableAnimations',
    (tester) async {
      final shortState = getHomeState(
        today: today,
        nextPayday: nextPayday,
        currentBalance: 764000,
        spentToday: 35000,
        tanggalTuaThreshold: 30000,
      );
      final longCelebration = const MascotCelebration(
        mood: MascotMood.cheer,
        message: 'Jatah hari ini masih utuh. Pakai buat yang paling kamu mau ya.',
        date: today,
      );

      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: shortState,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
          textScale: 1.3,
          disableAnimations: true,
        ),
      );
      await tester.pump();

      final shortCopy = getMascotCopy(
        state: HomeStateKind.normal,
        today: today,
        remainingToday: shortState.remainingToday,
      );
      final mascotTopShort = tester.getRect(find.byType(RecehMascot)).top;

      // Tapping bubble must NOT expand hero details.
      await tester.tap(find.text(shortCopy));
      await tester.pump();
      expect(find.text('Jatah awal Rp 88,8rb · Terpakai Rp 35rb'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Long message expands height downward while mascot top stays anchored.
      await tester.pumpWidget(
        _wrap(
          HeroCard(
            state: shortState,
            celebration: longCelebration,
            nextPayday: nextPayday,
            today: today,
            onRecordIncome: () {},
            onEditPayday: () {},
          ),
          textScale: 1.3,
          disableAnimations: true,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final longTextWidget = tester.widget<Text>(
        find.text(longCelebration.message),
      );
      expect(longTextWidget.overflow, isNot(TextOverflow.ellipsis));
      expect(longTextWidget.maxLines, isNull);
      expect(
        tester.getRect(find.byType(RecehMascot)).top,
        mascotTopShort,
      );
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Hero expand snaps instantly when disableAnimations is true.
      await tester.tap(find.text('Rp 53,8rb'));
      await tester.pump();
      expect(find.text('Kiriman 1 Des'), findsOneWidget);
      expect(find.byType(AnimatedSize), findsNothing);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );
}
