import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';

void main() {
  testWidgets(
    'QuickChips wraps inside 390px and undo restores balance and usageCount',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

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
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      final initialTemplates = await db.select(db.templates).get();
      final kopiBefore = initialTemplates.firstWhere((t) => t.label == 'Kopi');
      expect(kopiBefore.usageCount, 0);

      expect(find.text('Catat cepat'), findsNothing);
      final addButton = find.byTooltip('Tambah template catat cepat');
      expect(addButton, findsOneWidget);
      final addRect = tester.getRect(addButton);
      expect(addRect.right, lessThanOrEqualTo(370));
      for (final label in ['Kopi', 'Parkir', 'Makan']) {
        expect(find.text(label), findsOneWidget);
      }
      final scrollRect = tester.getRect(
        find.ancestor(
          of: find.text('Kopi'),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scrollRect.right, lessThanOrEqualTo(addRect.left));
      expect(find.text('12rb'), findsOneWidget);
      expect(find.text('2rb'), findsOneWidget);
      expect(find.text('15rb'), findsOneWidget);
      expect(find.text('Tambah'), findsNothing);

      await tester.tap(find.text('Kopi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.textContaining('Sisa uang Rp 788.000'), findsOneWidget);
      expect(find.textContaining('Tersimpan · Kopi −12rb'), findsOneWidget);
      final kopiAfterTap = await (db.select(
        db.templates,
      )..where((t) => t.id.equals(kopiBefore.id))).getSingle();
      expect(kopiAfterTap.usageCount, 1);

      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.textContaining('Sisa uang Rp 800.000'), findsOneWidget);
      final kopiAfterUndo = await (db.select(
        db.templates,
      )..where((t) => t.id.equals(kopiBefore.id))).getSingle();
      expect(kopiAfterUndo.usageCount, 0);
      expect(await db.select(db.transactions).get(), isEmpty);
    },
  );

  testWidgets('pinned add button stays unclipped inside 390px at 1.3x text scale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.3),
          ),
          child: TanggalTuaApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final addButton = find.byTooltip('Tambah template catat cepat');
    expect(addButton, findsOneWidget);
    final addRect = tester.getRect(addButton);
    expect(addRect.width, 44);
    expect(addRect.right, lessThanOrEqualTo(370));
  });
}
