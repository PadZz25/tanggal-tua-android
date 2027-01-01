import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/widgets/mascot.dart';

class _FixedTodayNotifier extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

void main() {
  testWidgets(
    'TodayList places header outside card and centers mascot when empty',
    (tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      await ensureSeeded(db, currentToday: '2026-11-22');
      await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
          .write(
            const SettingsEntriesCompanion(
              hasOnboarded: Value(true),
              openingBalance: Value(800000),
              openingDate: Value('2026-11-01'),
              nextPayday: Value('2026-12-01'),
              paydayRepeat: Value('monthly'),
              paydayDay: Value(1),
              theme: Value('light'),
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedTodayNotifier.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      final emptyFinder = find.text(UiStrings.emptyToday);
      expect(emptyFinder, findsOneWidget);
      final emptyCard = find.ancestor(
        of: emptyFinder,
        matching: find.byType(Container),
      ).first;
      expect(
        find.descendant(of: emptyCard, matching: find.byType(RecehMascot)),
        findsNothing,
      );
      // Only 1 Receh mascot exists on the entire Beranda (inside HeroCard).
      expect(find.byType(RecehMascot), findsOneWidget);
      expect(
        find.descendant(of: emptyCard, matching: find.text('Hari ini')),
        findsNothing,
      );
      expect(
        find.descendant(of: emptyCard, matching: find.text('Lihat semua')),
        findsNothing,
      );
      expect(find.text('Hari ini'), findsOneWidget);
      expect(find.text('Lihat semua'), findsOneWidget);
    },
  );

  testWidgets(
    'TodayList shows HH.mm time, formatShort, Tabungan badge, and dividers',
    (tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);

      await ensureSeeded(db, currentToday: '2026-11-22');
      await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
          .write(
            const SettingsEntriesCompanion(
              hasOnboarded: Value(true),
              openingBalance: Value(800000),
              openingDate: Value('2026-11-01'),
              nextPayday: Value('2026-12-01'),
              paydayRepeat: Value('monthly'),
              paydayDay: Value(1),
              theme: Value('light'),
            ),
          );

      final local1 = DateTime(2026, 11, 22, 9, 5).toIso8601String();
      final local2 = DateTime(2026, 11, 22, 14, 30).toIso8601String();
      final local3 = DateTime(2026, 11, 22, 19, 15).toIso8601String();

      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 't1',
              type: 'expense',
              amount: 18000,
              categoryId: const Value('cat-jajan'),
              note: 'Kopi susu',
              date: '2026-11-22',
              occurredAt: local1,
              source: 'quick',
              createdAt: local1,
              updatedAt: local1,
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 't2',
              type: 'income',
              amount: 500000,
              categoryId: const Value('cat-gaji-freelance'),
              note: 'Project kilat',
              date: '2026-11-22',
              occurredAt: local2,
              source: 'form',
              createdAt: local2,
              updatedAt: local2,
            ),
          );
      await db.into(db.goals).insert(
            GoalsCompanion.insert(
              id: 'goal-1',
              name: 'Dana darurat',
              targetAmount: 500000,
              startDate: '2026-11-01',
              deadline: '2027-01-31',
              status: 'active',
              createdAt: local3,
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 't3',
              type: 'expense',
              amount: 50000,
              categoryId: const Value('cat-tabungan'),
              goalId: const Value('goal-1'),
              note: 'Dana darurat',
              date: '2026-11-22',
              occurredAt: local3,
              source: 'form',
              createdAt: local3,
              updatedAt: local3,
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedTodayNotifier.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jajan · 09.05'), findsOneWidget);
      expect(find.text('Gaji/Freelance · 14.30'), findsOneWidget);
      expect(find.text('Tabungan · 19.15'), findsOneWidget);
      expect(find.text('−18rb'), findsOneWidget);
      expect(find.text('+500rb'), findsOneWidget);
      expect(find.text('−50rb'), findsOneWidget);
      expect(find.text('Tabungan'), findsOneWidget);
      expect(find.byType(Divider), findsNWidgets(2));

      await tester.ensureVisible(find.text('Dana darurat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dana darurat'));
      await tester.pump();
      expect(find.text(UiStrings.savingsLockedMessage), findsOneWidget);
    },
  );

  testWidgets('TodayList hides Tabungan badge for orphan goalId', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    await ensureSeeded(db, currentToday: '2026-11-22');
    await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
        .write(
          const SettingsEntriesCompanion(
            hasOnboarded: Value(true),
            openingBalance: Value(800000),
            openingDate: Value('2026-11-01'),
            nextPayday: Value('2026-12-01'),
            paydayRepeat: Value('monthly'),
            paydayDay: Value(1),
            theme: Value('light'),
          ),
        );
    final ts = DateTime(2026, 11, 22, 10, 0).toIso8601String();
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: 'orphan-tx',
            type: 'expense',
            amount: 20000,
            categoryId: const Value('cat-makan'),
            goalId: const Value('goal-missing'),
            note: 'Eks tabungan',
            date: '2026-11-22',
            occurredAt: ts,
            source: 'form',
            createdAt: ts,
            updatedAt: ts,
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedTodayNotifier.new),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Eks tabungan'), findsOneWidget);
    expect(find.text('Tabungan'), findsNothing);
  });
}
