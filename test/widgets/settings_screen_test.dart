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
      lastExportAt: Value('2026-11-12T09:00:00Z'),
      theme: Value('light'),
    ),
  );
  return db;
}

Widget _host(AppDatabase db) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      todayProvider.overrideWith(_FixedToday.new),
    ],
    child: MaterialApp(
      theme: appLightTheme,
      home: const Scaffold(
        body: Stack(
          children: [
            SettingsScreen(),
            AppToastOverlay(bottomOffset: 14),
          ],
        ),
      ),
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
    'SettingsScreen supports inline payday, balance validation, threshold, template undo/top order, backup label, inline import/reset',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = await _createDb();
      addTearDown(db.close);

      await tester.pumpWidget(_host(db));
      await tester.pumpAndSettle();

      // Weekly payday inline
      await tester.tap(find.text('Tiap minggu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rab'));
      await tester.pumpAndSettle();
      var s = await (db.select(
        db.settingsEntries,
      )..where((t) => t.id.equals('main'))).getSingle();
      expect(s.paydayRepeat, 'weekly');
      expect(s.paydayWeekday, 3);

      // Koreksi Saldo: reject negative and toast on zero delta
      final balanceField = find.widgetWithText(
        TextField,
        'Contoh: 420rb atau 420000',
      );
      final adjustBtn = find.text('Sesuaikan');
      await _scrollTo(tester, balanceField);
      await tester.enterText(balanceField, '-1000');
      await _scrollTo(tester, adjustBtn);
      await tester.tap(adjustBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('Masukkan saldo nyata antara Rp 0 sampai Rp 1.000.000.000'),
        findsOneWidget,
      );

      await tester.enterText(balanceField, '800000');
      await _scrollTo(tester, adjustBtn);
      await tester.tap(adjustBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('Saldomu sudah sama dengan angka tersebut'),
        findsOneWidget,
      );

      // PA-34 inline Batas Mode Tanggal Tua
      final thresholdField = find.widgetWithText(TextField, 'Contoh: 30rb');
      final thresholdSaveBtn = find.text('Simpan');
      await _scrollTo(tester, thresholdField);
      await tester.enterText(thresholdField, '45rb');
      await _scrollTo(tester, thresholdSaveBtn);
      await tester.tap(thresholdSaveBtn);
      await tester.pumpAndSettle();
      s = await (db.select(
        db.settingsEntries,
      )..where((t) => t.id.equals('main'))).getSingle();
      expect(s.tanggalTuaThreshold, 45000);

      // Templates: new template goes to top, delete supports undo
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

      // Scroll down to backup & about
      await _scrollTo(
        tester,
        find.text('Cadangan terakhir: 12 Nov 2026 (10 hari lalu)'),
      );
      expect(
        find.text('Cadangan terakhir: 12 Nov 2026 (10 hari lalu)'),
        findsOneWidget,
      );
      await _scrollTo(tester, find.text('Pilih berkas JSON cadangan'));
      expect(find.text('Gabungkan data'), findsOneWidget);
      expect(find.text('Ganti semua'), findsOneWidget);
      expect(find.text('Pilih berkas JSON cadangan'), findsOneWidget);

      // Inline delete confirmation panel
      final deleteAllBtn = find.text('Hapus semua data');
      await _scrollTo(tester, deleteAllBtn);
      await tester.tap(deleteAllBtn);
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.deleteAllConfirm), findsOneWidget);
      expect(find.text('Ya, hapus total'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Ya, hapus total'), findsNothing);

      // About card with mascot
      await _scrollTo(tester, find.textContaining('${UiStrings.appName} · '));
      expect(find.textContaining('${UiStrings.appName} · '), findsOneWidget);
    },
  );
}
