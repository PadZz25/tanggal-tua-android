import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/widgets/progress_bar.dart';

void main() {
  testWidgets('HeroProgressBar avoids ClipRRect and disables animation cleanly', (
    tester,
  ) async {
    Widget wrap({required double ratio, required bool disableAnimations}) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Scaffold(
            body: Center(
              child: HeroProgressBar(
                ratio: ratio,
                trackColor: const Color(0x33FFFFFF),
                fillColor: const Color(0xFFF5C04D),
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(wrap(ratio: 0.0, disableAnimations: false));
    expect(find.byType(ClipRRect), findsNothing);
    expect(find.byType(AnimatedFractionallySizedBox), findsNothing);

    await tester.pumpWidget(wrap(ratio: 0.6, disableAnimations: true));
    final anim = tester.widget<AnimatedFractionallySizedBox>(
      find.byType(AnimatedFractionallySizedBox),
    );
    expect(anim.duration, Duration.zero);
    expect(anim.widthFactor, 0.6);

    await tester.pumpWidget(wrap(ratio: 0.8, disableAnimations: false));
    final enabledAnim = tester.widget<AnimatedFractionallySizedBox>(
      find.byType(AnimatedFractionallySizedBox),
    );
    expect(enabledAnim.duration, const Duration(milliseconds: 300));
    expect(enabledAnim.widthFactor, 0.8);
  });
}
