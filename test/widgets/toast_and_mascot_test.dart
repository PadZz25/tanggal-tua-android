import 'package:drift/drift.dart' hide isNull, isNotNull;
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

  testWidgets('RecehMascot runs one-shot saveNod, tapHop, and milestoneBurst', (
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

    CustomPaint mascotPaint() => tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(RecehMascot),
        matching: find.byType(CustomPaint),
      ),
    );

    // Initially idle after settling initial frame
    await tester.pump();
    expect(mascotPaint().painter, isNotNull);
    expect(tester.binding.hasScheduledFrame, isFalse);

    // saveNod (380 ms)
    container.read(mascotReactionTickProvider.notifier).trigger();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.binding.hasScheduledFrame, isFalse);

    // milestoneBurst (650 ms)
    container.read(mascotReactionTickProvider.notifier).triggerMilestone();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 520));
    expect(tester.binding.hasScheduledFrame, isFalse);

    // tapHop (360 ms) via localReactionEvent
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: appLightTheme,
          home: const Scaffold(
            body: Center(
              child: RecehMascot(
                size: 40,
                reactToSaves: true,
                localReactionEvent: MascotReactionEvent(
                  tick: 1,
                  kind: MascotReactionKind.tapHop,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 280));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('RecehMascot idle alternates pose-swap blink and eased glance, pauses in background', (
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
              child: RecehMascot(
                size: 40,
                enableIdleBehavior: true,
              ),
            ),
          ),
        ),
      ),
    );

    // Step 0: blink fires after 5200 ms and ends cleanly after 150 ms
    await tester.pump(const Duration(milliseconds: 5250));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Step 1: glance fires after 6400 ms (120 ms forward -> 480 ms hold -> 120 ms reverse)
    await tester.pump(const Duration(milliseconds: 6450));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Background lifecycle cancels idle timer cleanly
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('RecehMascot skips reactions and idle timers when animations are disabled', (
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
                child: RecehMascot(
                  size: 40,
                  reactToSaves: true,
                  enableIdleBehavior: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    container.read(mascotReactionTickProvider.notifier).trigger();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    container.read(mascotReactionTickProvider.notifier).triggerMilestone();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pump(const Duration(seconds: 10));
    expect(tester.binding.hasScheduledFrame, isFalse);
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

  testWidgets(
    'combined first-log and milestone + budget crossing toasts stay readable and compact at 390px 1.3x',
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

      final container = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.0),
            ),
            child: const TanggalTuaApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Short 1-line toast at 1.0x stays compact single-row
      container.read(toastProvider.notifier).show(
        message: 'Tersimpan · Kopi −18rb',
        onUndo: () {},
      );
      await tester.pump();
      expect(
        tester.getRect(find.byType(AppToastOverlay)).height,
        lessThanOrEqualTo(72),
      );

      // Re-pump at 1.3x text scale for combined streak + budget crossing toasts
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

      // Combined first-log + budget crossing (1.3x)
      var undoCount = 0;
      const firstLogMsg =
          'Tersimpan · Ayam geprek ekstra pedas −30rb · Tercatat! Hari ke-2 berturut-turut. · Anggaran Makan sudah lewat Rp 15rb. Tidak apa-apa, kita pantau.';
      container.read(toastProvider.notifier).show(
        message: firstLogMsg,
        onUndo: () => undoCount++,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(firstLogMsg), findsOneWidget);
      final firstRect = tester.getRect(find.byType(AppToastOverlay));
      final quickAddRect = tester.getRect(find.byType(QuickAddBar));
      final undoRect1 = tester.getRect(
        find.widgetWithText(TextButton, 'Batalkan'),
      );
      expect(firstRect.height, lessThanOrEqualTo(220));
      expect(firstRect.bottom, lessThanOrEqualTo(quickAddRect.top));
      expect(undoRect1.width, greaterThanOrEqualTo(44));
      expect(undoRect1.height, greaterThanOrEqualTo(44));
      expect(undoRect1.right, lessThanOrEqualTo(390));
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      expect(undoCount, 1);

      // Combined milestone + budget crossing (1.3x)
      const milestoneMsg =
          'Tersimpan · Makan malam −45rb · Keren! Streak 7 hari berturut-turut. · Anggaran Makan sudah lewat Rp 15rb. Tidak apa-apa, kita pantau.';
      container.read(toastProvider.notifier).show(
        message: milestoneMsg,
        onUndo: () => undoCount++,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text(milestoneMsg), findsOneWidget);
      final mileRect = tester.getRect(find.byType(AppToastOverlay));
      final undoRect2 = tester.getRect(
        find.widgetWithText(TextButton, 'Batalkan'),
      );
      expect(mileRect.height, lessThanOrEqualTo(220));
      expect(mileRect.bottom, lessThanOrEqualTo(quickAddRect.top));
      expect(undoRect2.height, greaterThanOrEqualTo(44));
      await tester.tap(find.text('Batalkan'));
      await tester.pump();
      expect(undoCount, 2);
    },
  );
}
