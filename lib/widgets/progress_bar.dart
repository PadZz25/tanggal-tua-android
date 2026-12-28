import 'package:material_ui/material_ui.dart';

class HeroProgressBar extends StatelessWidget {
  const HeroProgressBar({
    super.key,
    required this.ratio,
    required this.trackColor,
    required this.fillColor,
    this.height = 8,
  });

  final double ratio;
  final Color trackColor;
  final Color fillColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    return Semantics(
      label: 'Pemakaian jatah hari ini ${(clamped * 100).round()} persen',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: Container(
          height: height,
          width: double.infinity,
          color: trackColor,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: clamped,
            child: Container(
              height: height,
              color: fillColor,
            ),
          ),
        ),
      ),
    );
  }
}
