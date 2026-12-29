import 'package:material_ui/material_ui.dart';

class HeroProgressBar extends StatelessWidget {
  const HeroProgressBar({
    super.key,
    required this.ratio,
    required this.trackColor,
    required this.fillColor,
    this.height = 10,
    this.semanticLabel,
  });

  final double ratio;
  final Color trackColor;
  final Color fillColor;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    final radius = BorderRadius.circular(height / 2);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final bar = RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(color: trackColor, borderRadius: radius),
          child: clamped <= 0.0
              ? null
              : Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    widthFactor: clamped,
                    heightFactor: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: fillColor,
                        borderRadius: radius,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );

    return Semantics(
      label:
          semanticLabel ??
          'Terpakai ${(clamped * 100).round()} persen dari jatah harian',
      child: bar,
    );
  }
}
