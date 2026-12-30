import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/home/quick_add_bar.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';
import 'package:tanggaltua/widgets/mascot.dart';

void main() {
  testWidgets('toast floats above QuickAddBar, lasts 5s, and undo runs once', (
    tester,
  ) async {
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

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    var undoCalls = 0;
    container.read(toastProvider.notifier).show(
      message: 'Tersimpan · Kopi −18rb',
      onUndo: () => undoCalls++,
    );
    await tester.pump();

    expect(find.text('Tersimpan · Kopi −18rb'), findsOneWidget);
    expect(find.text('Batalkan'), findsOneWidget);

    final toastRect = tester.getRect(find.byType(AppToastOverlay));
    final quickAddRect = tester.getRect(find.byType(QuickAddBar));
    expect(toastRect.bottom, lessThanOrEqualTo(quickAddRect.top));

    await tester.tap(find.text('Batalkan'));
    await tester.pump();
    expect(undoCalls, 1);
    expect(find.text('Tersimpan · Kopi −18rb'), findsNothing);

    container.read(toastProvider.notifier).show(
      message: 'Tersimpan · Es teh −5rb',
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Tersimpan · Es teh −5rb'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('Tersimpan · Es teh −5rb'), findsNothing);
  });

  testWidgets('RecehMascot performs one-shot scale 1.0 -> 1.1 -> 1.0 reaction', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: appLightTheme,
          home: const Scaffold(
            body: Center(
              child: RecehMascot(size: 40, reactToSaves: true),
            ),
          ),
        ),
      ),
    );

    ScaleTransition scaleTransition() => tester.widget<ScaleTransition>(
      find.descendant(
        of: find.byType(RecehMascot),
        matching: find.byType(ScaleTransition),
      ),
    );

    expect(scaleTransition().scale.value, closeTo(1.0, 0.001));

    container.read(mascotReactionTickProvider.notifier).trigger();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(scaleTransition().scale.value, greaterThan(1.08));

    await tester.pump(const Duration(milliseconds: 200));
    expect(scaleTransition().scale.value, closeTo(1.0, 0.001));
  });

  testWidgets('RecehMascot skips scale reaction when animations are disabled', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: appLightTheme,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: RecehMascot(size: 40, reactToSaves: true),
              ),
            ),
          ),
        ),
      ),
    );

    container.read(mascotReactionTickProvider.notifier).trigger();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));

    final scale = tester.widget<ScaleTransition>(
      find.descendant(
        of: find.byType(RecehMascot),
        matching: find.byType(ScaleTransition),
      ),
    );
    expect(scale.scale.value, closeTo(1.0, 0.001));
  });

  testWidgets('dark toast Batalkan button uses high-contrast amber ink', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: appDarkTheme,
          home: const Scaffold(
            body: Stack(
              children: [
                SizedBox.expand(),
                AppToastOverlay(bottomOffset: 84),
              ],
            ),
          ),
        ),
      ),
    );

    container.read(toastProvider.notifier).show(
      message: 'Tersimpan · Es teh −5rb',
      onUndo: () {},
    );
    await tester.pump();

    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Batalkan'),
    );
    expect(
      button.style?.foregroundColor?.resolve({}),
      const Color(0xFF7A4300),
    );
  });

  testWidgets('RecehMascot renders all 6 moods in light and dark themes', (
    tester,
  ) async {
    for (final theme in [appLightTheme, appDarkTheme]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Wrap(
                children: [
                  for (final mood in MascotMood.values)
                    RecehMascot(key: ValueKey(mood), mood: mood, size: 48),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(RecehMascot), findsNWidgets(6));
      for (final mood in MascotMood.values) {
        final widget = tester.widget<RecehMascot>(find.byKey(ValueKey(mood)));
        expect(widget.mood, mood);
      }
    }
  });
}
