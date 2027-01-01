import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/domain/copy.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';

void main() {
  testWidgets('onboarding -> Beranda -> quick-add + Batalkan -> Riwayat -> Pengaturan', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Onboarding step 1: saldo awal
    expect(
      find.text('Uang yang kamu pegang sekarang berapa?'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), '845rb');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    // Onboarding step 2: kiriman berikutnya
    expect(
      find.text('Kiriman atau gajian berikutnya tanggal berapa?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    // Onboarding step 3: pilih tema
    expect(find.text('Pilih tema tampilan'), findsOneWidget);
    await tester.tap(find.text('Lihat jatah harianku'));
    await tester.pumpAndSettle();

    // Onboarding step 4: pratinjau jatah
    expect(find.text('Siap dimulai!'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();

    // Beranda shows hero and compact "Sisa uang" line
    expect(find.textContaining('Sisa uang Rp 845.000'), findsOneWidget);

    // Quick-add "kopi 18rb" updates balance immediately
    await tester.enterText(
      find.widgetWithText(TextField, 'Ketik: kopi 18rb'),
      'kopi 18rb',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('Sisa uang Rp 827.000'), findsOneWidget);
    expect(find.text('Kopi'), findsWidgets);

    // Undo restores exact balance
    expect(find.text('Batalkan'), findsOneWidget);
    await tester.tap(find.text('Batalkan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Sisa uang Rp 845.000'), findsOneWidget);

    // Navigate to Riwayat
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);

    // Navigate to Ringkasan (tab 3)
    await tester.tap(find.text('Ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Minggu'), findsOneWidget);
    expect(find.text('Bulan'), findsOneWidget);

    // Navigate back to Beranda, open Pengaturan via header gear, verify dark theme switch and version
    await tester.tap(find.text('Beranda'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tampilan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('${UiStrings.appName} · ${UiStrings.versionLabel}'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('${UiStrings.appName} · ${UiStrings.versionLabel}'),
      findsOneWidget,
    );
  });

  testWidgets('Batalkan toast auto-dismisses after 5 seconds without swipe', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '500rb');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat jatah harianku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Ketik: kopi 18rb'),
      'teh 5rb',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Batalkan'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 3100));
    expect(find.text('Batalkan'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pumpAndSettle();

    expect(find.text('Batalkan'), findsNothing);
    expect(find.textContaining('Sisa uang Rp 495.000'), findsOneWidget);
  });
}
