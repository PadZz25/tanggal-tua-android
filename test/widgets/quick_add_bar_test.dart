import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/streak.dart';
import 'package:tanggaltua/features/home/quick_add_bar.dart';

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
    'QuickAddBar shows live preview for expense, income, and hides on invalid',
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

      // Expense preview
      await tester.enterText(input, 'kopi 18rb');
      await tester.pump();
      expect(find.text('Jajan · Rp 18rb'), findsOneWidget);

      // Income preview (+ prefix)
      await tester.enterText(input, '+500rb freelance');
      await tester.pump();
      expect(find.text('Gaji/Freelance · +Rp 500rb'), findsOneWidget);

      // Income preview (keyword)
      await tester.enterText(input, 'kiriman ortu 1jt');
      await tester.pump();
      expect(find.text('Kiriman ortu · +Rp 1jt'), findsOneWidget);

      // Invalid input: no preview while typing, hint below capsule on submit
      await tester.enterText(input, 'kopi');
      await tester.pump();
      expect(find.textContaining(' · Rp'), findsNothing);
      expect(find.textContaining(' · +Rp'), findsNothing);
      expect(find.text('Tambah nominal, mis. 10rb'), findsNothing);

      await tester.tap(find.byTooltip('Simpan catatan cepat'));
      await tester.pump();
      final hintFinder = find.text('Tambah nominal, mis. 10rb');
      expect(hintFinder, findsOneWidget);
      final hintRect = tester.getRect(hintFinder);
      final fieldRect = tester.getRect(input);
      expect(hintRect.top, greaterThan(fieldRect.bottom));

      // Typing again clears error hint
      await tester.enterText(input, 'kopi 18rb');
      await tester.pump();
      expect(find.text('Tambah nominal, mis. 10rb'), findsNothing);
      expect(find.text('Jajan · Rp 18rb'), findsOneWidget);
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
    expect(
      find.text(
        'Tersimpan · Kopi −18rb · ${getFirstLogTodayCopy('2026-11-22', 1)}',
      ),
      findsOneWidget,
    );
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
}
