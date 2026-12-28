import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/export_import.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester, {
    required ThemeData theme,
    required void Function(ImportMode? result) onResult,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final mode = await showImportModeDialog(context);
                  onResult(mode);
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final caseConfig in [
    (name: 'light 1.0x', theme: appLightTheme, scale: 1.0),
    (name: 'dark 1.0x', theme: appDarkTheme, scale: 1.0),
    (name: 'dark 1.3x', theme: appDarkTheme, scale: 1.3),
  ]) {
    testWidgets(
      'showImportModeDialog spaces stacked buttons cleanly (${caseConfig.name})',
      (tester) async {
        await pumpHost(
          tester,
          theme: caseConfig.theme,
          textScale: caseConfig.scale,
          onResult: (_) {},
        );

        await tester.tap(find.text('Buka'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final mergeRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Gabungkan'),
        );
        final replaceRect = tester.getRect(
          find.widgetWithText(FilledButton, 'Ganti semua'),
        );
        final cancelRect = tester.getRect(
          find.widgetWithText(TextButton, 'Batal'),
        );

        expect(replaceRect.top - mergeRect.bottom, greaterThanOrEqualTo(9.99));
        expect(cancelRect.top - replaceRect.bottom, greaterThanOrEqualTo(5.99));

        expect(mergeRect.height, greaterThanOrEqualTo(48.0));
        expect(replaceRect.height, greaterThanOrEqualTo(48.0));
        expect(cancelRect.height, greaterThanOrEqualTo(48.0));

        expect(replaceRect.width, closeTo(mergeRect.width, 0.5));
        expect(cancelRect.width, closeTo(mergeRect.width, 0.5));
      },
    );
  }

  testWidgets('showImportModeDialog returns selected mode or null on dismiss', (
    tester,
  ) async {
    ImportMode? lastResult;
    var callCount = 0;

    await pumpHost(
      tester,
      theme: appLightTheme,
      onResult: (mode) {
        lastResult = mode;
        callCount++;
      },
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gabungkan'));
    await tester.pumpAndSettle();
    expect(callCount, 1);
    expect(lastResult, ImportMode.merge);
    expect(find.text('Impor cadangan'), findsNothing);

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti semua'));
    await tester.pumpAndSettle();
    expect(callCount, 2);
    expect(lastResult, ImportMode.replace);
    expect(find.text('Impor cadangan'), findsNothing);

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(callCount, 3);
    expect(lastResult, isNull);
    expect(find.text('Impor cadangan'), findsNothing);

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(callCount, 4);
    expect(lastResult, isNull);
    expect(find.text('Impor cadangan'), findsNothing);
  });
}
