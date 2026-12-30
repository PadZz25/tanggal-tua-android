import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/streak.dart';
import 'package:tanggaltua/features/home/hero_card.dart';
import 'package:tanggaltua/widgets/mascot.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

Future<AppDatabase> _createSeededDb({
  int openingBalance = 800000,
  String today = '2026-11-22',
  List<String> priorExpenseDates = const [],
}) async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: today);
  await (db.update(db.settingsEntries)..where((t) => t.id.equals('main'))).write(
    SettingsEntriesCompanion(
      hasOnboarded: const Value(true),
      openingBalance: Value(openingBalance),
      openingDate: const Value('2026-11-01'),
      nextPayday: const Value('2026-12-01'),
      paydayRepeat: const Value('monthly'),
      paydayDay: const Value(1),
      theme: const Value('light'),
    ),
  );
  if (priorExpenseDates.isNotEmpty) {
    await db.batch((b) {
      b.insertAll(db.transactions, [
        for (var i = 0; i < priorExpenseDates.length; i++)
          TransactionsCompanion.insert(
            id: 'prior-$i',
            type: 'expense',
            amount: 10000,
            categoryId: const Value('cat-makan'),
            note: 'Makan $i',
            date: priorExpenseDates[i],
            occurredAt: '${priorExpenseDates[i]}T12:00:00Z',
            source: 'quick',
            createdAt: '${priorExpenseDates[i]}T12:00:00Z',
            updatedAt: '${priorExpenseDates[i]}T12:00:00Z',
          ),
      ]);
    });
  }
  return db;
}

void main() {
  testWidgets(
    'Home header renders streak pill at 390px without overflow at 1.0x and 1.3x scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createSeededDb();
      addTearDown(db.close);

      for (final scale in [1.0, 1.3]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('scale-$scale'),
            overrides: [
              databaseProvider.overrideWithValue(db),
              todayProvider.overrideWith(_FixedToday.new),
            ],
            child: const TanggalTuaApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0 hari'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.text('0 hari')).right, lessThanOrEqualTo(390));
      }
    },
  );

  testWidgets('streak pill exposes standalone semantics node separate from app title', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final db = await _createSeededDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedToday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      final pillFinder = find.bySemanticsLabel('Streak mencatat 0 hari');
      expect(pillFinder, findsOneWidget);
      final node = tester.getSemantics(pillFinder);
      expect(node.label, 'Streak mencatat 0 hari');
      expect(node.label, isNot(contains('Tanggal Tua')));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'StreakSheet orders Catat transaksi primary above secondary no_spend and opens TransactionSheet',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createSeededDb();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedToday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('0 hari'));
      await tester.pumpAndSettle();

      expect(find.text('Streak Mencatat'), findsOneWidget);
      expect(find.text('0 hari berturut-turut'), findsOneWidget);
      expect(find.text('Streak terpanjang: 0 hari'), findsOneWidget);
      expect(find.text('14 hari terakhir'), findsOneWidget);
      expect(
        find.text(
          'Mencatat pengeluaran atau pemasukan sudah otomatis menyambung streak.',
        ),
        findsOneWidget,
      );

      final primaryFinder = find.widgetWithText(FilledButton, 'Catat transaksi');
      final secondaryFinder = find.widgetWithText(
        OutlinedButton,
        'Hari ini tidak ada pengeluaran',
      );
      expect(primaryFinder, findsOneWidget);
      expect(secondaryFinder, findsOneWidget);
      expect(
        tester.getRect(primaryFinder).bottom,
        lessThan(tester.getRect(secondaryFinder).top),
      );

      // Tapping primary button closes StreakSheet and opens TransactionSheet
      await tester.tap(primaryFinder);
      await tester.pumpAndSettle();
      expect(find.text('Streak Mencatat'), findsNothing);
      expect(find.text('Tambah Transaksi'), findsOneWidget);
    },
  );

  testWidgets(
    'Decision 2: expense removes no_spend mark and undo restores original mark',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const today = '2026-11-22';
      final db = await _createSeededDb(today: today);
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedToday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Mark today as no_spend
      await tester.tap(find.text('0 hari'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hari ini tidak ada pengeluaran'));
      await tester.pumpAndSettle();

      expect(find.text('1 hari'), findsOneWidget);
      final marksAfterNoSpend = await db.select(db.dayMarks).get();
      expect(marksAfterNoSpend.length, 1);
      final originalCreatedAt = marksAfterNoSpend.first.createdAt;

      // Re-open sheet: no_spend button disabled, cancel mark button visible
      await tester.tap(find.text('1 hari'));
      await tester.pumpAndSettle();
      final disabledBtn = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Hari ini tidak ada pengeluaran'),
      );
      expect(disabledBtn.onPressed, isNull);
      expect(find.text('Batalkan penanda hari ini'), findsOneWidget);
      expect(find.text('Hari ini sudah tercatat di streakmu.'), findsOneWidget);
      await tester.tap(find.byTooltip('Tutup panel'));
      await tester.pumpAndSettle();

      // Record an expense via QuickAddBar -> auto-removes no_spend mark
      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      await tester.enterText(input, 'kopi 18rb');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(await db.select(db.dayMarks).get(), isEmpty);
      expect(find.text('1 hari'), findsOneWidget);

      // Undo restores both deleted expense and original no_spend mark
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(await db.select(db.transactions).get(), isEmpty);
      final restoredMarks = await db.select(db.dayMarks).get();
      expect(restoredMarks.length, 1);
      expect(restoredMarks.first.date, today);
      expect(restoredMarks.first.createdAt, originalCreatedAt);
      expect(find.text('1 hari'), findsOneWidget);
    },
  );

  testWidgets(
    '3-day milestone celebrates, undo reverts, next tx & date change & urgent state clear it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var now = DateTime(2026, 11, 22, 10, 0);
      final db = await _createSeededDb(
        openingBalance: 800000,
        today: '2026-11-22',
        priorExpenseDates: ['2026-11-20', '2026-11-21'],
      );
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Streak is 2 pending today
      expect(find.text('2 hari'), findsOneWidget);

      // Save tx -> hits 3-day milestone
      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      await tester.enterText(input, 'kopi 10rb');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('3 hari'), findsOneWidget);
      expect(find.text('Tersimpan · Kopi −10rb'), findsOneWidget);
      expect(
        find.textContaining('Keren! Streak 3 hari berturut-turut.'),
        findsNothing,
      );
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RecehMascot>(
              find.descendant(
                of: find.byType(HeroCard),
                matching: find.byType(RecehMascot),
              ),
            )
            .mood,
        MascotMood.cheer,
      );
      var settings = await (db.select(db.settingsEntries)
            ..where((t) => t.id.equals('main')))
          .getSingle();
      expect(settings.lastCelebratedStreak, 3);

      // Undo milestone reverts lastCelebratedStreak to 0 and clears cheer
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      settings = await (db.select(db.settingsEntries)
            ..where((t) => t.id.equals('main')))
          .getSingle();
      expect(settings.lastCelebratedStreak, 0);
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsNothing,
      );

      // Re-trigger milestone 3
      await tester.enterText(input, 'kopi 10rb');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsOneWidget,
      );

      // Decision 3a: next transaction clears celebration
      await tester.enterText(input, 'teh 5rb');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsNothing,
      );

      // Re-test Decision 3b & 3c directly via mascotCelebrationProvider
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TanggalTuaApp)),
      );
      container.read(mascotCelebrationProvider.notifier).show(
            const MascotCelebration(
              mood: MascotMood.cheer,
              message: 'Keren! Streak 3 hari berturut-turut terjaga.',
              date: '2026-11-22',
            ),
          );
      await tester.pump();
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsOneWidget,
      );

      // Decision 3c: spending past daily allowance enters over and clears celebration
      await tester.enterText(input, 'makan 150rb');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(container.read(mascotCelebrationProvider), isNull);
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsNothing,
      );

      // Decision 3b: advancing day + resuming clears celebration
      container.read(mascotCelebrationProvider.notifier).show(
            const MascotCelebration(
              mood: MascotMood.cheer,
              message: 'Keren! Streak 7 hari berturut-turut terjaga.',
              date: '2026-11-22',
            ),
          );
      await tester.pump();
      now = DateTime(2026, 11, 23, 8, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(container.read(todayProvider), addDays('2026-11-22', 1));
      expect(container.read(mascotCelebrationProvider), isNull);
    },
  );

  testWidgets(
    '3-day milestone via no_spend keeps toast concise and displays HeroCard bubble',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createSeededDb(
        today: '2026-11-22',
        priorExpenseDates: ['2026-11-20', '2026-11-21'],
      );
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedToday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('2 hari'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hari ini tidak ada pengeluaran'));
      await tester.pumpAndSettle();

      expect(
        find.text('Tersimpan · Hari ini tanpa pengeluaran'),
        findsOneWidget,
      );
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RecehMascot>(
              find.descendant(
                of: find.byType(HeroCard),
                matching: find.byType(RecehMascot),
              ),
            )
            .mood,
        MascotMood.cheer,
      );
    },
  );
}
