import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

void main() {
  testWidgets(
    'Onboarding 4 steps validates Rp 0, supports presets, weekly schedule, theme cards, and Ubah',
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

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            todayProvider.overrideWith(_FixedToday.new),
          ],
          child: const TanggalTuaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Reject empty and Rp 0
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      expect(
        find.text(
          'Masukkan nominal antara Rp 1 sampai Rp 1.000.000.000 (mis. 850rb)',
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Lanjut'));
      await tester.pump();
      expect(
        find.text(
          'Masukkan nominal antara Rp 1 sampai Rp 1.000.000.000 (mis. 850rb)',
        ),
        findsOneWidget,
      );

      // Preset 850rb
      await tester.tap(find.text('850rb'));
      await tester.pump();
      expect(find.text('Terbaca: Rp 850.000'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      // Step 2: weekly schedule on Friday (5)
      await tester.tap(find.text('Tiap minggu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jum'));
      await tester.pumpAndSettle();
      expect(
        find.text('Kiriman berikutnya: Jumat, 27 Nov (5 hari lagi)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      // Step 3: theme radio cards
      expect(find.text('Langkah 3 dari 3 (Opsional)'), findsOneWidget);
      await tester.tap(find.text('Gelap Tenang'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );

      await tester.tap(find.text('Lihat jatah harianku'));
      await tester.pumpAndSettle();

      // Step 4: summary & Ubah returns to step 3
      expect(find.text('Siap dimulai!'), findsOneWidget);
      expect(find.text('Boleh jajan hari ini'), findsOneWidget);
      await tester.tap(find.text('Ubah'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih tema tampilan'), findsOneWidget);

      await tester.tap(find.text('Lihat jatah harianku'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();

      final saved = await (db.select(
        db.settingsEntries,
      )..where((t) => t.id.equals('main'))).getSingle();
      expect(saved.hasOnboarded, isTrue);
      expect(saved.openingBalance, 850000);
      expect(saved.paydayRepeat, 'weekly');
      expect(saved.paydayWeekday, 5);
      expect(saved.nextPayday, '2026-11-27');
      expect(saved.theme, 'dark');
    },
  );
}
