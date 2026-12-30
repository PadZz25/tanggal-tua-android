import 'dart:async';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/features/history/history_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

Future<AppDatabase> _createDb() async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: '2026-11-22');
  await (db.update(db.settingsEntries)..where((t) => t.id.equals('main'))).write(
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
  return db;
}

Widget _host(
  AppDatabase db, {
  Key? scopeKey,
  Stream<Set<String>> Function(Ref ref)? goalIdsOverride,
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      databaseProvider.overrideWithValue(db),
      todayProvider.overrideWith(_FixedToday.new),
      if (goalIdsOverride != null)
        goalIdsProvider.overrideWith((ref) => goalIdsOverride(ref)),
    ],
    child: MaterialApp(
      theme: appLightTheme,
      home: const Scaffold(
        body: Stack(
          children: [
            HistoryScreen(),
            AppToastOverlay(bottomOffset: 14),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('empty HistoryScreen shows card with Catat transaksi CTA', (
    tester,
  ) async {
    final db = await _createDb();
    addTearDown(db.close);

    await tester.pumpWidget(_host(db));
    await tester.pumpAndSettle();

    expect(find.text('Tambah'), findsOneWidget);
    expect(find.text(UiStrings.emptyHistory), findsOneWidget);
    expect(find.text('Catat transaksi'), findsOneWidget);
  });

  testWidgets(
    'HistoryScreen filters adjustments, uses trash button with undo, and removes swipe',
    (tester) async {
      final db = await _createDb();
      addTearDown(db.close);

      final t1 = DateTime(2026, 11, 22, 9, 5).toIso8601String();
      final t2 = DateTime(2026, 11, 22, 10, 0).toIso8601String();
      final t3 = DateTime(2026, 11, 22, 11, 0).toIso8601String();
      await db.batch((b) {
        b.insertAll(db.transactions, [
          TransactionsCompanion.insert(
            id: 'exp-1',
            type: 'expense',
            amount: 18000,
            categoryId: const Value('cat-jajan'),
            note: 'Kopi susu',
            date: '2026-11-22',
            occurredAt: t1,
            source: 'quick',
            createdAt: t1,
            updatedAt: t1,
          ),
          TransactionsCompanion.insert(
            id: 'adj-pos',
            type: 'adjustment',
            amount: 10000,
            note: 'Koreksi naik',
            date: '2026-11-22',
            occurredAt: t2,
            source: 'form',
            createdAt: t2,
            updatedAt: t2,
          ),
          TransactionsCompanion.insert(
            id: 'adj-neg',
            type: 'adjustment',
            amount: -5000,
            note: 'Koreksi turun',
            date: '2026-11-22',
            occurredAt: t3,
            source: 'form',
            createdAt: t3,
            updatedAt: t3,
          ),
        ]);
      });

      await tester.pumpWidget(_host(db));
      await tester.pumpAndSettle();

      expect(find.byType(Dismissible), findsNothing);
      expect(find.text('Keluar −18rb'), findsOneWidget);
      expect(find.text('Jajan · 09.05'), findsOneWidget);
      expect(find.text('+10rb'), findsOneWidget);
      expect(find.text('−5rb'), findsOneWidget);

      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('Koreksi turun'), findsOneWidget);
      expect(find.text('Koreksi naik'), findsNothing);

      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Koreksi naik'), findsOneWidget);
      expect(find.text('Koreksi turun'), findsNothing);

      await tester.tap(find.text('Semua'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Hapus transaksi Kopi susu'));
      await tester.pumpAndSettle();
      expect(find.text('Kopi susu'), findsNothing);
      expect(find.text('Dihapus · Kopi susu'), findsOneWidget);

      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      expect(find.text('Kopi susu'), findsOneWidget);
    },
  );

  testWidgets('HistoryScreen PA-10 locks during loading/error and unlocks orphan', (
    tester,
  ) async {
    final db = await _createDb();
    addTearDown(db.close);

    final ts = DateTime(2026, 11, 22, 12, 0).toIso8601String();
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: 'tx-goal',
            type: 'expense',
            amount: 50000,
            categoryId: const Value('cat-tabungan'),
            goalId: const Value('goal-missing'),
            note: 'Tabungan lama',
            date: '2026-11-22',
            occurredAt: ts,
            source: 'form',
            createdAt: ts,
            updatedAt: ts,
          ),
        );

    final pending = StreamController<Set<String>>();
    addTearDown(pending.close);
    await tester.pumpWidget(
      _host(
        db,
        scopeKey: const ValueKey('loading'),
        goalIdsOverride: (_) => pending.stream,
      ),
    );
    await tester.pump();
    expect(find.text('Tabungan'), findsOneWidget);
    expect(find.text('Keluar −50rb'), findsNothing);
    await tester.tap(find.byTooltip('Hapus transaksi Tabungan lama'));
    await tester.pump();
    expect(find.text(UiStrings.savingsLockedMessage), findsOneWidget);
    expect(await db.select(db.transactions).get(), hasLength(1));

    await tester.pumpWidget(
      _host(
        db,
        scopeKey: const ValueKey('error'),
        goalIdsOverride: (_) => Stream.error(Exception('fail')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tabungan'), findsOneWidget);
    expect(find.text('Keluar −50rb'), findsNothing);

    await tester.pumpWidget(
      _host(
        db,
        scopeKey: const ValueKey('empty'),
        goalIdsOverride: (_) => Stream.value(const {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tabungan'), findsNothing);
    expect(find.text('Keluar −50rb'), findsOneWidget);
  });
}
