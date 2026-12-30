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
    final featureStroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * s
      ..strokeCap = StrokeCap.round;
    final featureFill = Paint()..color = inkColor;

    _paintCoinBase(canvas, s);
    _paintEyes(canvas, s, featureStroke, featureFill);
    _paintMouth(canvas, s, featureStroke);
    _paintCheeks(canvas, s);
    _paintAccents(canvas, s);
  }

  void _paintCoinBase(Canvas canvas, double s) {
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
  }

  void _paintCheeks(Canvas canvas, double s) {
    final cheekPaint = Paint()..color = const Color(0xB3E8896B);
    canvas.drawCircle(Offset(14 * s, 27 * s), 2.4 * s, cheekPaint);
    canvas.drawCircle(Offset(34 * s, 27 * s), 2.4 * s, cheekPaint);
  }

  void _paintEyes(Canvas canvas, double s, Paint stroke, Paint fill) {
    switch (mood) {
      case MascotMood.sleepy:
        final leftEye = Path()
          ..moveTo(15.5 * s, 21.5 * s)
          ..quadraticBezierTo(18 * s, 23.1 * s, 20.5 * s, 21.5 * s);
        final rightEye = Path()
          ..moveTo(27.5 * s, 21.5 * s)
          ..quadraticBezierTo(30 * s, 23.1 * s, 32.5 * s, 21.5 * s);
        canvas.drawPath(leftEye, stroke);
        canvas.drawPath(rightEye, stroke);
      case MascotMood.cheer:
        final leftEye = Path()
          ..moveTo(15 * s, 21.5 * s)
          ..cubicTo(16.3 * s, 19.5 * s, 19.2 * s, 19.5 * s, 20.5 * s, 21.5 * s);
        final rightEye = Path()
          ..moveTo(27.5 * s, 21.5 * s)
          ..cubicTo(28.8 * s, 19.5 * s, 31.7 * s, 19.5 * s, 33 * s, 21.5 * s);
        canvas.drawPath(leftEye, stroke);
        canvas.drawPath(rightEye, stroke);
      case MascotMood.wink:
        canvas.drawCircle(Offset(18 * s, 21 * s), 2.2 * s, fill);
        final rightEye = Path()
          ..moveTo(27.5 * s, 21.5 * s)
          ..cubicTo(28.7 * s, 20.3 * s, 31.3 * s, 20.3 * s, 32.5 * s, 21.5 * s);
        canvas.drawPath(rightEye, stroke);
      case MascotMood.smile:
      case MascotMood.flat:
      case MascotMood.oops:
        canvas.drawCircle(Offset(18 * s, 21 * s), 2.2 * s, fill);
        canvas.drawCircle(Offset(30 * s, 21 * s), 2.2 * s, fill);
    }
  }

  void _paintMouth(Canvas canvas, double s, Paint stroke) {
    switch (mood) {
      case MascotMood.smile:
      case MascotMood.wink:
        final mouth = Path()
          ..moveTo(17 * s, 28 * s)
          ..quadraticBezierTo(24 * s, 33.4 * s, 31 * s, 28 * s);
        canvas.drawPath(mouth, stroke);
      case MascotMood.cheer:
        final mouth = Path()
          ..moveTo(16 * s, 26.5 * s)
          ..cubicTo(18.2 * s, 31 * s, 29.8 * s, 31 * s, 32 * s, 26.5 * s);
        final wideStroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * s
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(mouth, wideStroke);
      case MascotMood.flat:
        canvas.drawLine(
          Offset(18 * s, 29 * s),
          Offset(30 * s, 29 * s),
          stroke,
        );
      case MascotMood.oops:
        canvas.drawCircle(Offset(24 * s, 29.5 * s), 2.8 * s, stroke);
      case MascotMood.sleepy:
        final thinStroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(20 * s, 29.5 * s),
          Offset(28 * s, 29.5 * s),
          thinStroke,
        );
    }
  }

  void _paintAccents(Canvas canvas, double s) {
    switch (mood) {
      case MascotMood.cheer:
        final rayPaint = Paint()
          ..color = edgeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * s
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(11 * s, 11 * s), Offset(13 * s, 8 * s), rayPaint);
        canvas.drawLine(Offset(37 * s, 11 * s), Offset(35 * s, 8 * s), rayPaint);
        canvas.drawLine(Offset(24 * s, 7 * s), Offset(24 * s, 4 * s), rayPaint);
      case MascotMood.smile:
      case MascotMood.flat:
      case MascotMood.oops:
      case MascotMood.sleepy:
      case MascotMood.wink:
        break;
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
