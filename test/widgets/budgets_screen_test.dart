import 'dart:ui' show SemanticsAction;

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/budgets/budgets_screen.dart';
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

Widget _host(
  ProviderContainer container, {
  bool dark = false,
  bool disableAnimations = false,
  double textScale = 1.0,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: dark ? appDarkTheme : appLightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: const BudgetsScreen(),
    ),
  );
}

void main() {
  testWidgets(
    'BudgetsScreen handles empty state, create, validation, edit, and delete with undo preserving createdAt',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, disableAnimations: true));
      await tester.pumpAndSettle();

      // Empty state
      expect(find.text('Belum ada anggaran kategori'), findsOneWidget);

      // Open create sheet from empty state CTA
      await tester.tap(find.widgetWithText(FilledButton, 'Atur anggaran').last);
      await tester.pumpAndSettle();
      expect(find.text('Atur Anggaran Kategori'), findsOneWidget);

      // Validation error for invalid nominal
      await tester.enterText(find.byType(TextField), '500');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nominal anggaran antara Rp 1.000 sampai Rp 1.000.000.000.'),
        findsOneWidget,
      );

      // Select Jajan in 3-column grid, pick Minggu, enter 50rb
      await tester.tap(find.text('Jajan'));
      await tester.tap(find.text('Minggu'));
      await tester.enterText(find.byType(TextField), '50rb');
      await tester.pumpAndSettle();
      expect(find.text('Rp 50.000 per minggu'), findsOneWidget);

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Anggaran Jajan disimpan'), findsOneWidget);
      expect(find.text('Sisa Rp 50rb dari Rp 50rb'), findsOneWidget);

      final original = (await repo.getAllBudgets()).single;
      expect(original.categoryId, 'cat-jajan');
      expect(original.period, BudgetPeriod.week);

      // Verify Semantics node on budget card is tappable
      final handle = tester.ensureSemantics();
      try {
        final node = tester.getSemantics(find.textContaining('Sisa Rp 50rb'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      } finally {
        handle.dispose();
      }

      // Tap budget card to edit
      await tester.tap(find.textContaining('Sisa Rp 50rb'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Anggaran Jajan'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '100rb');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Anggaran Jajan diperbarui'), findsOneWidget);
      expect(find.text('Sisa Rp 100rb dari Rp 100rb'), findsOneWidget);

      final edited = (await repo.getAllBudgets()).single;
      expect(edited.createdAt, original.createdAt);

      // Delete and undo restores exact budget snapshot
      await tester.tap(find.textContaining('Sisa Rp 100rb'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(
        find.text('Anggaran Jajan dihapus (riwayat transaksi tetap aman)'),
        findsOneWidget,
      );
      expect(await repo.getAllBudgets(), isEmpty);

      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      final restored = (await repo.getAllBudgets()).single;
      expect(restored, edited);
    },
  );

  testWidgets(
    'BudgetsScreen disables Atur anggaran when all expense categories are budgeted and renders cleanly at 1.3x dark',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);
      final expenseCats = (await repo.getAllCategories())
          .where((c) => c.kind == CategoryKind.expense && !c.isSystem)
          .toList();
      for (final cat in expenseCats) {
        await repo.upsertBudget(
          categoryId: cat.id,
          period: BudgetPeriod.month,
          amount: 100000,
        );
      }

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_host(container, dark: true, textScale: 1.3));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final addBtn = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Atur anggaran'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(addBtn.onPressed, isNull);
    },
  );
}
