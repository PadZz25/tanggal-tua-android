import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/home/quick_add_bar.dart';
import 'package:tanggaltua/features/home/quick_chips.dart';
import 'package:tanggaltua/features/transactions/transaction_sheet.dart';

class _FixedTodayNotifier extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

Future<AppDatabase> _createSeededDb() async {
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

void main() {
  testWidgets(
    'QuickAddBar swaps QuickChips for tappable correction chips on valid input',
    (tester) async {
      final db = await _createSeededDb();
      addTearDown(db.close);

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

      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      expect(find.byType(QuickChips), findsOneWidget);

      // Expense preview replaces QuickChips
      await tester.enterText(input, 'kopi 18rb');
      await tester.pump();
      expect(find.byType(QuickChips), findsNothing);
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Jajan'), findsOneWidget);
      expect(find.text('Rp 18rb'), findsOneWidget);

      // Income preview (+ prefix)
      await tester.enterText(input, '+500rb freelance');
      await tester.pump();
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Gaji/Freelance'), findsOneWidget);
      expect(find.text('+Rp 500rb'), findsOneWidget);

      // Income preview (keyword)
      await tester.enterText(input, 'kiriman ortu 1jt');
      await tester.pump();
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Kiriman ortu'), findsOneWidget);
      expect(find.text('+Rp 1jt'), findsOneWidget);

      // Invalid input keeps QuickChips visible and shows hint below capsule on submit
      await tester.enterText(input, 'kopi');
      await tester.pump();
      expect(find.byType(QuickChips), findsOneWidget);
      expect(find.text('Tambah nominal, mis. 10rb'), findsNothing);

      await tester.tap(find.byTooltip('Simpan catatan cepat'));
      await tester.pump();
      final hintFinder = find.text('Tambah nominal, mis. 10rb');
      expect(hintFinder, findsOneWidget);
      expect(
        tester.getRect(hintFinder).top,
        greaterThan(tester.getRect(input).bottom),
      );

      // Typing again clears error hint
      await tester.enterText(input, 'kopi 18rb');
      await tester.pump();
      expect(find.text('Tambah nominal, mis. 10rb'), findsNothing);
      expect(find.byType(QuickChips), findsNothing);
      expect(find.text('Jajan'), findsOneWidget);
    },
  );

  testWidgets(
    'correcting type/category saves keyword_overrides, applies on next input, and undo reverts both',
    (tester) async {
      final db = await _createSeededDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);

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

      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      await tester.enterText(input, 'beli matcha di mall 22rb');
      await tester.pump();

      // Switch category to Makan via picker sheet
      await tester.tap(find.byKey(const ValueKey('quick_add_category_chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Makan'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('quick_add_category_chip')),
          matching: find.text('Makan'),
        ),
        findsOneWidget,
      );

      // Save corrected transaction -> persists stripped phrase override "matcha mall"
      await tester.tap(find.byTooltip('Simpan catatan cepat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final overrides = await repo.getAllKeywordOverrides();
      expect(overrides.length, 1);
      expect(overrides.single.phrase, 'matcha mall');
      expect(overrides.single.type, TransactionType.expense);
      expect(overrides.single.categoryId, 'cat-makan');

      // Undo reverts both tx and override
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(await repo.getAllTransactions(), isEmpty);
      expect(await repo.getAllKeywordOverrides(), isEmpty);

      // Correct type Keluar -> Masuk and save
      await tester.enterText(input, 'ojol 50rb');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quick_add_type_chip')));
      await tester.pump();
      expect(find.text('Masuk'), findsOneWidget);
      await tester.tap(find.byTooltip('Simpan catatan cepat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      // Next input with "ojol" automatically guesses Masuk
      await tester.enterText(input, 'ojol 35rb');
      await tester.pump();
      expect(find.text('Masuk'), findsOneWidget);
    },
  );

  testWidgets(
    'manual form button carries draft (full corrected and partial) and clears only on save',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);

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

      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');

      // Partial text (no amount) carries note, keeps QuickAddBar intact on cancel
      await tester.enterText(input, 'matcha');
      await tester.pump();
      await tester.tap(find.byTooltip('Buka form lengkap'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TransactionSheet),
          matching: find.text('matcha'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Tutup panel'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, 'matcha');

      // Full text with manual correction carries note, amount, type, and category; clears on save
      await tester.enterText(input, 'matcha 22rb');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quick_add_type_chip')));
      await tester.pump();
      await tester.tap(find.byTooltip('Buka form lengkap'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(TransactionSheet),
          matching: find.text('22000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(TransactionSheet),
          matching: find.text('Matcha'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(find.text('Tersimpan · Matcha +22rb'), findsOneWidget);
    },
  );

  testWidgets('QuickAddBar submit clears input, unfocuses, and shows toast', (
    tester,
  ) async {
    final db = await _createSeededDb();
    addTearDown(db.close);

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

    final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
    await tester.tap(input);
    await tester.enterText(input, 'kopi 18rb');
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);

    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    expect(find.text('Tersimpan · Kopi −18rb'), findsOneWidget);
  });

  testWidgets('NavigationBar hides while keyboard viewInsets bottom > 0', (
    tester,
  ) async {
    final db = await _createSeededDb();
    addTearDown(db.close);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(() => tester.view.resetViewInsets());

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

    expect(find.byType(QuickAddBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets(
    'QuickAddBar releases focus when opening Pengaturan, manual form, and switching tabs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);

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

      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      FocusNode focusNode() => tester.widget<TextField>(input).focusNode!;

      // 1. Gear -> Pengaturan -> Kembali
      await tester.tap(input);
      await tester.pump();
      expect(focusNode().hasFocus, isTrue);
      await tester.tap(find.byTooltip('Pengaturan'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(focusNode().hasFocus, isFalse);

      // 2. Manual form -> cancel (draft kept, focus released) and save (cleared, focus released)
      await tester.tap(input);
      await tester.enterText(input, 'matcha');
      await tester.pump();
      expect(focusNode().hasFocus, isTrue);
      await tester.tap(find.byTooltip('Buka form lengkap'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tutup panel'));
      await tester.pumpAndSettle();
      expect(focusNode().hasFocus, isFalse);
      expect(tester.widget<TextField>(input).controller!.text, 'matcha');

      await tester.tap(input);
      await tester.enterText(input, 'matcha 22rb');
      await tester.pump();
      await tester.tap(find.byTooltip('Buka form lengkap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(focusNode().hasFocus, isFalse);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);

      // 3. Switch tab via Lihat semua -> back to Beranda
      await tester.tap(input);
      await tester.pump();
      expect(focusNode().hasFocus, isTrue);
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      expect(focusNode().hasFocus, isFalse);

      // 4. Switch tab via bottom nav Ringkasan -> back to Beranda
      await tester.tap(input);
      await tester.pump();
      expect(focusNode().hasFocus, isTrue);
      await tester.tap(find.text('Ringkasan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      expect(focusNode().hasFocus, isFalse);
    },
  );

  testWidgets(
    'undo restores previous keyword override (type, category, updatedAt) instead of deleting it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);

      const originalTs = '2026-11-01T08:00:00Z';
      await repo.upsertKeywordOverride(
        phrase: 'matcha',
        type: TransactionType.expense,
        categoryId: 'cat-jajan',
        updatedAt: originalTs,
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

      final input = find.widgetWithText(TextField, 'Ketik: kopi 18rb');
      await tester.enterText(input, 'matcha 22rb');
      await tester.pump();
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Jajan'), findsOneWidget);

      // Change type Keluar -> Masuk and pick Beasiswa
      await tester.tap(find.byKey(const ValueKey('quick_add_type_chip')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('quick_add_category_chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beasiswa'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Simpan catatan cepat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final overwritten = await repo.getKeywordOverride('matcha');
      expect(overwritten, isNotNull);
      expect(overwritten!.type, TransactionType.income);
      expect(overwritten.categoryId, 'cat-beasiswa');

      // Undo must restore exact previous override (including updatedAt).
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final restored = await repo.getKeywordOverride('matcha');
      expect(
        restored,
        const KeywordOverrideRecord(
          phrase: 'matcha',
          type: TransactionType.expense,
          categoryId: 'cat-jajan',
          updatedAt: originalTs,
        ),
      );
      expect(await repo.getAllTransactions(), isEmpty);

      // Next input predicts Jajan / Keluar again.
      await tester.enterText(input, 'matcha 18rb');
      await tester.pump();
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Jajan'), findsOneWidget);
    },
  );
}
