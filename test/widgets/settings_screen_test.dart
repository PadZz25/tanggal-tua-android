import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';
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
      lastExportAt: Value('2026-11-12T09:00:00Z'),
      theme: Value('light'),
    ),
  );
  return db;
}

Widget _host(AppDatabase db, {double textScale = 1.0}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      todayProvider.overrideWith(_FixedToday.new),
    ],
    child: MaterialApp(
      theme: appLightTheme,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const SettingsScreen(),
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(target, 140, scrollable: scrollable);
  await tester.pumpAndSettle();
  final centerY = tester.getCenter(target).dy;
  if (centerY < 90) {
    await tester.drag(scrollable, Offset(0, 120 - centerY));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'SettingsScreen shows compact menu without nominals and navigates to all 1-level detail pages',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createDb();
      addTearDown(db.close);

      await tester.pumpWidget(_host(db));
      await tester.pumpAndSettle();

      // Main menu: clean header, zero nominals, 1-line values, footer.
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(
        find.text(
          'Sesuaikan tampilan, jadwal kiriman, saldo, dan cadangan datamu.',
        ),
        findsNothing,
      );
      expect(find.textContaining('Rp 800.000'), findsNothing);
      expect(find.textContaining('Rp 30.000'), findsNothing);
      expect(find.text('800rb'), findsNothing);
      expect(find.text('30rb'), findsNothing);

      expect(find.text('Jadwal kiriman'), findsOneWidget);
      expect(find.text('Tiap bulan'), findsOneWidget);
      expect(find.text('Saldo & batas'), findsOneWidget);
      expect(find.text('Template cepat'), findsOneWidget);
      expect(find.text('Tampilan'), findsOneWidget);
      expect(find.text('Terang'), findsOneWidget);
      expect(find.text('Pengingat'), findsOneWidget);
      expect(find.text('Mati'), findsOneWidget);
      expect(find.text('Cadangan & data'), findsOneWidget);
      expect(find.text('10 hari lalu'), findsOneWidget);
      expect(
        find.text('${UiStrings.appName} · ${UiStrings.versionLabel}'),
        findsOneWidget,
      );

      // Detail 1: Jadwal kiriman -> change to weekly Rab -> back updates menu value
      await tester.tap(find.text('Jadwal kiriman'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiap minggu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rab'));
      await tester.pumpAndSettle();
      var s = await (db.select(
        db.settingsEntries,
      )..where((t) => t.id.equals('main'))).getSingle();
      expect(s.paydayRepeat, 'weekly');
      expect(s.paydayWeekday, 3);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Tiap minggu'), findsOneWidget);

      // Detail 2: Saldo & batas -> balance validation, accurate Mode Tanggal Tua copy, threshold update
      await tester.tap(find.text('Saldo & batas'));
      await tester.pumpAndSettle();
      final balanceField = find.widgetWithText(TextField, 'Contoh: 420rb');
      final adjustBtn = find.text('Sesuaikan');
      await _scrollTo(tester, balanceField);
      await tester.enterText(balanceField, '-1000');
      await tester.tap(adjustBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('Masukkan saldo nyata antara Rp 0 sampai Rp 1.000.000.000'),
        findsOneWidget,
      );

      await tester.enterText(balanceField, '800000');
      await tester.tap(adjustBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('Saldomu sudah sama dengan angka tersebut'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Mode Tanggal Tua aktif saat jatah awal harian di bawah angka ini, atau sisa hari ini tinggal 20% atau kurang.',
        ),
        findsOneWidget,
      );
      final thresholdField = find.widgetWithText(TextField, 'Contoh: 30rb');
      final thresholdSaveBtn = find.text('Simpan');
      await _scrollTo(tester, thresholdField);
      await tester.enterText(thresholdField, '45rb');
      await tester.tap(thresholdSaveBtn);
      await tester.pumpAndSettle();
      s = await (db.select(
        db.settingsEntries,
      )..where((t) => t.id.equals('main'))).getSingle();
      expect(s.tanggalTuaThreshold, 45000);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      // Detail 3: Template cepat -> top order and delete with undo
      await tester.tap(find.text('Template cepat'));
      await tester.pumpAndSettle();
      final repo = TanggalTuaRepository(db);
      final added = await repo.addTemplate(
        label: 'Es teh',
        amount: 5000,
        categoryId: 'cat-jajan',
      );
      await tester.pumpAndSettle();
      final allTpls = await repo.getAllTemplates();
      expect(allTpls.first.id, added.id);

      final deleteEsTehBtn = find.byTooltip('Hapus template Es teh');
      await _scrollTo(tester, deleteEsTehBtn);
      await tester.tap(deleteEsTehBtn);
      await tester.pumpAndSettle();
      expect(find.text('Template Es teh dihapus'), findsOneWidget);
      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      expect((await repo.getAllTemplates()).any((t) => t.id == added.id), isTrue);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      // Detail 4: Tampilan -> switch to Gelap -> back updates menu value
      await tester.tap(find.text('Tampilan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gelap'));
      await tester.pumpAndSettle();
      expect(find.text('Tema tampilan diperbarui'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Gelap'), findsOneWidget);

      // Detail 5: Cadangan & data -> backup label, replace warning, inline delete confirm
      await _scrollTo(tester, find.text('Cadangan & data'));
      await tester.tap(find.text('Cadangan & data'));
      await tester.pumpAndSettle();
      expect(
        find.text('Cadangan terakhir: 12 Nov 2026 (10 hari lalu)'),
        findsOneWidget,
      );
      expect(find.text('Gabungkan'), findsOneWidget);
      expect(find.text('Ganti semua'), findsOneWidget);
      expect(find.text('Pilih berkas JSON'), findsOneWidget);

      await tester.tap(find.text('Ganti semua'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Semua data di perangkat ini akan diganti dengan isi berkas.',
        ),
        findsOneWidget,
      );

      final deleteAllBtn = find.text('Hapus semua data').last;
      await _scrollTo(tester, deleteAllBtn);
      await tester.tap(deleteAllBtn);
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.deleteAllConfirm), findsOneWidget);
      expect(find.text('Ya, hapus total'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Ya, hapus total'), findsNothing);
    },
  );

  testWidgets(
    'SettingsScreen and detail pages render cleanly at 1.3x text scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createDb();
      addTearDown(db.close);

      await tester.pumpWidget(_host(db, textScale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Saldo & batas'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Template cepat'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Cadangan & data'));
      await tester.tap(find.text('Cadangan & data'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
