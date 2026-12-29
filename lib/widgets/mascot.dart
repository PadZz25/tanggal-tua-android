import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../domain/models.dart';
import '../theme/app_theme.dart';

class RecehMascot extends StatelessWidget {
  const RecehMascot({
    super.key,
    this.mood = MascotMood.smile,
    this.size = 40,
    this.reactToSaves = false,
  });

  final MascotMood mood;
  final double size;
  final bool reactToSaves;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final art = RepaintBoundary(
      child: CustomPaint(
        painter: _RecehPainter(
          mood: mood,
          coinColor: colors.coin,
          edgeColor: colors.coinEdge,
          inkColor: colors.coinInk,
        ),
      ),
    );

    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: reactToSaves ? _ReactiveMascotScale(child: art) : art,
      ),
    );
  }
}

class _ReactiveMascotScale extends ConsumerStatefulWidget {
  const _ReactiveMascotScale({required this.child});

  final Widget child;

  @override
  ConsumerState<_ReactiveMascotScale> createState() =>
      _ReactiveMascotScaleState();
}

class _ReactiveMascotScaleState extends ConsumerState<_ReactiveMascotScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.1)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.1, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(mascotReactionTickProvider, (prev, next) {
      if (prev == null || next == prev) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.stop();
        _controller.value = 0;
        return;
      }
      _controller.forward(from: 0);
    });

    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

class _RecehPainter extends CustomPainter {
  _RecehPainter({
    required this.mood,
    required this.coinColor,
    required this.edgeColor,
    required this.inkColor,
  });

  final MascotMood mood;
  final Color coinColor;
  final Color edgeColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48.0;
    final center = Offset(24 * s, 24 * s);

    canvas.drawCircle(center, 22 * s, Paint()..color = coinColor);
    canvas.drawCircle(
      center,
      17 * s,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s,
    );

    final cheekPaint = Paint()..color = const Color(0xB3E8896B);
    canvas.drawCircle(Offset(14 * s, 27 * s), 2.4 * s, cheekPaint);
    canvas.drawCircle(Offset(34 * s, 27 * s), 2.4 * s, cheekPaint);

    final featureStroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * s
      ..strokeCap = StrokeCap.round;

    final featureFill = Paint()..color = inkColor;

    if (mood == MascotMood.sleepy) {
      final leftEye = Path()
        ..moveTo(15.5 * s, 21.5 * s)
        ..quadraticBezierTo(18 * s, 23.1 * s, 20.5 * s, 21.5 * s);
      final rightEye = Path()
        ..moveTo(27.5 * s, 21.5 * s)
        ..quadraticBezierTo(30 * s, 23.1 * s, 32.5 * s, 21.5 * s);
      canvas.drawPath(leftEye, featureStroke);
      canvas.drawPath(rightEye, featureStroke);
    } else {
      canvas.drawCircle(Offset(18 * s, 21 * s), 2.2 * s, featureFill);
      canvas.drawCircle(Offset(30 * s, 21 * s), 2.2 * s, featureFill);
    }

    switch (mood) {
      case MascotMood.smile:
        final mouth = Path()
          ..moveTo(17 * s, 28 * s)
          ..quadraticBezierTo(24 * s, 33.4 * s, 31 * s, 28 * s);
        canvas.drawPath(mouth, featureStroke);
      case MascotMood.flat:
        canvas.drawLine(
          Offset(18 * s, 29 * s),
          Offset(30 * s, 29 * s),
          featureStroke,
        );
      case MascotMood.oops:
        canvas.drawCircle(Offset(24 * s, 29.5 * s), 2.8 * s, featureStroke);
      case MascotMood.sleepy:
        canvas.drawLine(
          Offset(20 * s, 29.5 * s),
          Offset(28 * s, 29.5 * s),
          featureStroke..strokeWidth = 2.0 * s,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _RecehPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.coinColor != coinColor ||
        oldDelegate.edgeColor != edgeColor ||
        oldDelegate.inkColor != inkColor;
  }
}
