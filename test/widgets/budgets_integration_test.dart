import 'dart:ui' show SemanticsAction;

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
import 'package:tanggaltua/domain/dates.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/budgets/budgets_screen.dart';
import 'package:tanggaltua/features/home/hero_card.dart';
import 'package:tanggaltua/features/home/quick_add_bar.dart';
import 'package:tanggaltua/features/transactions/transaction_sheet.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';
import 'package:tanggaltua/widgets/mascot.dart';

class _FixedToday extends TodayNotifier {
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
    'Beranda budget banner respects payday > budget priority, shows habis/hampir styling, has tappable Semantics, and opens BudgetsScreen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);
      await repo.upsertBudget(
        categoryId: 'cat-makan',
        period: BudgetPeriod.week,
        amount: 50000,
      );
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 40000,
        categoryId: 'cat-makan',
        note: 'Makan siang',
        date: '2026-11-21',
        source: TransactionSource.quick,
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Makan hampir habis'), findsOneWidget);
      final hampirMat = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Makan hampir habis'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(hampirMat.color, AppColors.light.statusHampirBg);

      // Semantics on alert banner is tappable
      final handle = tester.ensureSemantics();
      try {
        final node = tester.getSemantics(find.text('Makan hampir habis'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      } finally {
        handle.dispose();
      }

      // Payday banner suppresses budget alert until dismissed (Decision 3 Opsi A)
      container.read(paydayRolledBannerProvider.notifier).show();
      await tester.pumpAndSettle();
      expect(find.text('Makan hampir habis'), findsNothing);
      container.read(paydayRolledBannerProvider.notifier).dismiss();
      await tester.pumpAndSettle();
      expect(find.text('Makan hampir habis'), findsOneWidget);

      // Cross into habis -> switches to statusHabisBg
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'cat-makan',
        note: 'Makan malam',
        date: '2026-11-22',
        source: TransactionSource.quick,
      );
      await tester.pumpAndSettle();
      expect(find.text('Makan lewat Rp 10rb'), findsOneWidget);
      final habisMat = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Makan lewat Rp 10rb'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(habisMat.color, AppColors.light.statusHabisBg);

      // Adding second critical budget shows "+1 lagi"
      await repo.upsertBudget(
        categoryId: 'cat-jajan',
        period: BudgetPeriod.week,
        amount: 50000,
      );
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 42000,
        categoryId: 'cat-jajan',
        note: 'Kopi',
        date: '2026-11-22',
        source: TransactionSource.quick,
      );
      await tester.pumpAndSettle();
      expect(find.text('Makan lewat Rp 10rb · +1 lagi'), findsOneWidget);

      // Tapping banner navigates to BudgetsScreen
      await tester.tap(find.text('Makan lewat Rp 10rb · +1 lagi'));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetsScreen), findsOneWidget);
    },
  );

  testWidgets(
    'budget crossing toast triggers via QuickAddBar, QuickChips, and new TransactionSheet, not on edit',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);
      await repo.upsertBudget(
        categoryId: 'cat-jajan',
        period: BudgetPeriod.week,
        amount: 20000,
      );
      await repo.upsertBudget(
        categoryId: 'cat-makan',
        period: BudgetPeriod.week,
        amount: 50000,
      );
      // Pre-seed a quick chip template for Jajan 18rb
      await repo.addTemplate(
        label: 'Kopi susu',
        amount: 18000,
        categoryId: 'cat-jajan',
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. QuickChips tap -> crosses 80% (18k / 20k)
      await tester.tap(find.text('Kopi susu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Tersimpan · Kopi susu −18rb\nAnggaran Jajan hampir habis'),
        findsOneWidget,
      );

      // 2. QuickAddBar -> crosses 100% (18k + 12k = 30k / 20k)
      await tester.enterText(
        find.widgetWithText(TextField, 'Ketik: kopi 18rb'),
        'boba 12rb',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Tersimpan · Boba −12rb\nAnggaran Jajan lewat Rp 10rb'),
        findsOneWidget,
      );

      // 3. New TransactionSheet -> crosses 80% on Makan (45k / 50k)
      await tester.tap(find.byTooltip('Tambah transaksi lengkap'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(TransactionSheet),
              matching: find.byType(TextField),
            )
            .first,
        '45rb',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tersimpan · Makan −45rb\nAnggaran Makan hampir habis'),
        findsOneWidget,
      );

      // 4. Editing existing Makan tx to 80rb must NOT trigger crossing toast (Opsi A)
      await tester.drag(
        find.byKey(const PageStorageKey<String>('home_list')),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Makan').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(TransactionSheet),
              matching: find.byType(TextField),
            )
            .first,
        '80rb',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Diperbarui · Makan'), findsOneWidget);
      expect(find.textContaining('Anggaran Makan sudah lewat'), findsNothing);
    },
  );

  testWidgets(
    'end-to-end combined milestone streak + budget crossing toast at 390px 1.3x undoes cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = await _createSeededDb();
      addTearDown(db.close);
      final repo = TanggalTuaRepository(db);
      // Yesterday and day before logged -> next tx today hits 3-day milestone!
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'cat-makan',
        note: 'Kemarin',
        date: addDays('2026-11-22', -1),
        source: TransactionSource.quick,
      );
      await repo.addTransaction(
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'cat-makan',
        note: 'Dua hari lalu',
        date: addDays('2026-11-22', -2),
        source: TransactionSource.quick,
      );
      await repo.upsertBudget(
        categoryId: 'cat-makan',
        period: BudgetPeriod.week,
        amount: 50000,
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const TanggalTuaApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Ketik: kopi 18rb'),
        'makan siang 25rb',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(
        find.text('Tersimpan · Makan siang −25rb\nAnggaran Makan lewat Rp 15rb'),
        findsOneWidget,
      );
      expect(find.textContaining('Keren! Streak 3 hari berturut-turut.'), findsNothing);
      expect(find.textContaining('Tidak apa-apa, kita pantau'), findsNothing);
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
      expect(find.text('Makan lewat Rp 15rb'), findsOneWidget);

      final toastRect = tester.getRect(find.byType(AppToastOverlay));
      final quickAddRect = tester.getRect(find.byType(QuickAddBar));
      final undoRect = tester.getRect(
        find.widgetWithText(TextButton, 'Batalkan'),
      );
      // ignore: avoid_print
      print(
        'TOAST 390x844 @ 1.3x: height=${toastRect.height.toStringAsFixed(1)}px (${(toastRect.height / 844 * 100).toStringAsFixed(1)}%), undo=${undoRect.width.toStringAsFixed(1)}x${undoRect.height.toStringAsFixed(1)}',
      );
      expect(toastRect.height, lessThanOrEqualTo(220));
      expect(toastRect.bottom, lessThanOrEqualTo(quickAddRect.top));
      expect(undoRect.width, greaterThanOrEqualTo(44));
      expect(undoRect.height, greaterThanOrEqualTo(44));

      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(container.read(streakProvider).currentStreak, 2);
      expect(container.read(homeStateProvider)?.spentToday, 0);
      expect(
        (await repo.getSettings()).lastCelebratedStreak,
        0,
      );
      expect(
        find.text('Keren! Streak 3 hari berturut-turut terjaga.'),
        findsNothing,
      );
    },
  );
}
