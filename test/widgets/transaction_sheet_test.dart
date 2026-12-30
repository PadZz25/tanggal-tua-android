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
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/transactions/transaction_sheet.dart';
import 'package:tanggaltua/theme/app_theme.dart';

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

Widget _modalHost(
  AppDatabase db, {
  Key? scopeKey,
  TransactionRecord? existing,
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
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => showTransactionSheet(ctx, existing: existing),
              child: const Text('Buka Sheet'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'new TransactionSheet defaults to Makan/Kiriman ortu, fills empty note, and renders full grid labels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createDb();
      addTearDown(db.close);

      await tester.pumpWidget(_modalHost(db));
      await tester.tap(find.text('Buka Sheet'));
      await tester.pumpAndSettle();

      // Grid contains Transport with no ellipsis truncation
      final transportText = tester.widget<Text>(find.text('Transport'));
      expect(transportText.overflow, isNull);
      expect(find.byTooltip('Tutup panel'), findsOneWidget);

      // Save expense with blank note -> defaults to Makan
      await tester.enterText(find.byType(TextField).first, '18rb');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      var txs = await db.select(db.transactions).get();
      expect(txs.length, 1);
      expect(txs.first.categoryId, 'cat-makan');
      expect(txs.first.note, 'Makan');

      // Re-open sheet and switch to income -> defaults to Kiriman ortu
      await tester.tap(find.text('Buka Sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pemasukan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '250rb');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      txs = await db.select(db.transactions).get();
      expect(txs.length, 2);
      final incomeTx = txs.firstWhere((t) => t.type == 'income');
      expect(incomeTx.categoryId, 'cat-kiriman-ortu');
      expect(incomeTx.note, 'Kiriman ortu');
    },
  );

  testWidgets('adjustment edit hides type/category and preserves negative sign', (
    tester,
  ) async {
    final db = await _createDb();
    addTearDown(db.close);

    const adj = TransactionRecord(
      id: 'adj-1',
      type: TransactionType.adjustment,
      amount: -15000,
      categoryId: null,
      note: 'Koreksi saldo',
      date: '2026-11-22',
      occurredAt: '2026-11-22T10:00:00Z',
      source: TransactionSource.form,
      createdAt: '2026-11-22T10:00:00Z',
      updatedAt: '2026-11-22T10:00:00Z',
    );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: adj.id,
            type: 'adjustment',
            amount: -15000,
            note: adj.note,
            date: adj.date,
            occurredAt: adj.occurredAt,
            source: 'form',
            createdAt: adj.createdAt,
            updatedAt: adj.updatedAt,
          ),
        );

    await tester.pumpWidget(_modalHost(db, existing: adj));
    await tester.tap(find.text('Buka Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Pengeluaran'), findsNothing);
    expect(find.text('Kategori'), findsNothing);
    expect(find.text('Hapus'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '25rb');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final saved = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals('adj-1'))).getSingle();
    expect(saved.type, 'adjustment');
    expect(saved.amount, -25000);
  });

  testWidgets('PA-10 locks goal transaction while goalIds loading or error', (
    tester,
  ) async {
    final db = await _createDb();
    addTearDown(db.close);

    const linkedTx = TransactionRecord(
      id: 'sav-1',
      type: TransactionType.expense,
      amount: 50000,
      categoryId: 'cat-tabungan',
      goalId: 'goal-1',
      note: 'Setor target',
      date: '2026-11-22',
      occurredAt: '2026-11-22T10:00:00Z',
      source: TransactionSource.form,
      createdAt: '2026-11-22T10:00:00Z',
      updatedAt: '2026-11-22T10:00:00Z',
    );

    // Loading state -> locked (fail-closed)
    final pendingController = StreamController<Set<String>>();
    addTearDown(pendingController.close);
    await tester.pumpWidget(
      _modalHost(
        db,
        scopeKey: const ValueKey('loading'),
        existing: linkedTx,
        goalIdsOverride: (_) => pendingController.stream,
      ),
    );
    await tester.tap(find.text('Buka Sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Transaksi Tabungan'), findsOneWidget);
    expect(find.text(UiStrings.savingsLockedMessage), findsOneWidget);
    expect(find.text('Buka'), findsNothing);

    // Error state -> locked (fail-closed)
    await tester.pumpWidget(
      _modalHost(
        db,
        scopeKey: const ValueKey('error'),
        existing: linkedTx,
        goalIdsOverride: (_) => Stream.error(Exception('db fail')),
      ),
    );
    await tester.tap(find.text('Buka Sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Transaksi Tabungan'), findsOneWidget);
    expect(find.text(UiStrings.savingsLockedMessage), findsOneWidget);
    expect(find.text('Buka'), findsNothing);

    // Active goal present -> locked with Buka button
    await tester.pumpWidget(
      _modalHost(
        db,
        scopeKey: const ValueKey('active'),
        existing: linkedTx,
        goalIdsOverride: (_) => Stream.value({'goal-1'}),
      ),
    );
    await tester.tap(find.text('Buka Sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Transaksi Tabungan'), findsOneWidget);
    expect(find.text('Buka'), findsOneWidget);
  });

  testWidgets('PA-10 allows editing orphan goal transaction and clears goalId', (
    tester,
  ) async {
    final db = await _createDb();
    addTearDown(db.close);

    const orphanTx = TransactionRecord(
      id: 'sav-orphan',
      type: TransactionType.expense,
      amount: 50000,
      categoryId: 'cat-makan',
      goalId: 'goal-missing',
      note: 'Eks tabungan',
      date: '2026-11-22',
      occurredAt: '2026-11-22T10:00:00Z',
      source: TransactionSource.form,
      createdAt: '2026-11-22T10:00:00Z',
      updatedAt: '2026-11-22T10:00:00Z',
    );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: orphanTx.id,
            type: 'expense',
            amount: orphanTx.amount,
            categoryId: const Value('cat-makan'),
            goalId: const Value('goal-missing'),
            note: orphanTx.note,
            date: orphanTx.date,
            occurredAt: orphanTx.occurredAt,
            source: 'form',
            createdAt: orphanTx.createdAt,
            updatedAt: orphanTx.updatedAt,
          ),
        );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_modalHost(db, existing: orphanTx));
    await tester.tap(find.text('Buka Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Ubah Transaksi'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '60rb');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final saved = await (db.select(
      db.transactions,
    )..where((t) => t.id.equals('sav-orphan'))).getSingle();
    expect(saved.amount, 60000);
    expect(saved.goalId, isNull);
  });
}
