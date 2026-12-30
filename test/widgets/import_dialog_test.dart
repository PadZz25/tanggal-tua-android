import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/features/settings/settings_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester, {
    required ThemeData theme,
    required void Function(bool result) onResult,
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
                  final confirmed = await showReplaceImportConfirmDialog(context);
                  onResult(confirmed);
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
      'showReplaceImportConfirmDialog spaces buttons cleanly (${caseConfig.name})',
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

        final confirmRect = tester.getRect(
          find.widgetWithText(FilledButton, 'Ya, ganti semua'),
        );
        final cancelRect = tester.getRect(
          find.widgetWithText(OutlinedButton, 'Batal'),
        );

        expect(cancelRect.top - confirmRect.bottom, greaterThanOrEqualTo(9.99));
        expect(confirmRect.height, greaterThanOrEqualTo(48.0));
        expect(cancelRect.height, greaterThanOrEqualTo(48.0));
        expect(cancelRect.width, closeTo(confirmRect.width, 0.5));
      },
    );
  }

  testWidgets('showReplaceImportConfirmDialog returns true only on confirm', (
    tester,
  ) async {
    bool? lastResult;
    var callCount = 0;

    await pumpHost(
      tester,
      theme: appLightTheme,
      onResult: (result) {
        lastResult = result;
        callCount++;
      },
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, ganti semua'));
    await tester.pumpAndSettle();
    expect(callCount, 1);
    expect(lastResult, isTrue);

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(callCount, 2);
    expect(lastResult, isFalse);

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(callCount, 3);
    expect(lastResult, isFalse);
  });
}
