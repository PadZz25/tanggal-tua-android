import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../domain/models.dart';
import '../theme/app_theme.dart';

const double _kCanvasMargin = 14.0;
const double _kCoinViewBox = 48.0;
const double _kPaddedViewBox = _kCoinViewBox + _kCanvasMargin * 2;
const List<Duration> _kSmileIdleIntervals = [
  Duration(milliseconds: 5200),
  Duration(milliseconds: 6400),
  Duration(milliseconds: 5800),
  Duration(milliseconds: 7200),
];
const Duration _kCalmBlinkInterval = Duration(milliseconds: 6200);
const Duration _kBlinkDuration = Duration(milliseconds: 150);
const Duration _kGlanceTransition = Duration(milliseconds: 120);
const Duration _kGlanceHold = Duration(milliseconds: 480);

class RecehMascot extends StatelessWidget {
  const RecehMascot({
    super.key,
    this.mood = MascotMood.smile,
    this.size = 40,
    this.reactToSaves = false,
    this.enableIdleBehavior = false,
    this.localReactionEvent,
  });

  final MascotMood mood;
  final double size;
  final bool reactToSaves;
  final bool enableIdleBehavior;
  final MascotReactionEvent? localReactionEvent;

  @override
  Widget build(BuildContext context) {
    final isInteractive =
        reactToSaves || enableIdleBehavior || localReactionEvent != null;

    if (!isInteractive) {
      final colors = context.appColors;
      return Semantics(
        excludeSemantics: true,
        child: SizedBox(
          width: size,
          height: size,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: RecehPainter(
                mood: mood,
                coinColor: colors.coin,
                edgeColor: colors.coinEdge,
                inkColor: colors.coinInk,
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: _AnimatedRecehMascot(
          mood: mood,
          size: size,
          reactToSaves: reactToSaves,
          enableIdleBehavior: enableIdleBehavior,
          localReactionEvent: localReactionEvent,
        ),
      ),
    );
  }
}

class _AnimatedRecehMascot extends ConsumerStatefulWidget {
  const _AnimatedRecehMascot({
    required this.mood,
    required this.size,
    required this.reactToSaves,
    required this.enableIdleBehavior,
    required this.localReactionEvent,
  });

  final MascotMood mood;
  final double size;
  final bool reactToSaves;
  final bool enableIdleBehavior;
  final MascotReactionEvent? localReactionEvent;

  @override
  ConsumerState<_AnimatedRecehMascot> createState() =>
      _AnimatedRecehMascotState();
}

class _AnimatedRecehMascotState extends ConsumerState<_AnimatedRecehMascot>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _reactionController;
  late final AnimationController _glanceController;

  MascotReactionKind? _activeReaction;
  Timer? _idleTimer;
  Timer? _blinkEndTimer;
  Timer? _glanceHoldTimer;

  bool _isBlinking = false;
  bool _idleGlanceInProgress = false;
  bool _glanceRightNext = true;
  double _glanceDir = 1.0;
  int _idleStep = 0;

  bool _animationsDisabled = false;
  bool _tickerEnabled = true;
  bool _isAppResumed = true;
  bool _depsInitialized = false;

  bool get _canRunIdle =>
      widget.enableIdleBehavior &&
      !_animationsDisabled &&
      _tickerEnabled &&
      _isAppResumed &&
      (widget.mood == MascotMood.smile ||
          widget.mood == MascotMood.flat ||
          widget.mood == MascotMood.oops);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reactionController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 380),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() {
              _activeReaction = null;
              _reactionController.value = 0;
            });
            _scheduleNextIdle();
          }
        });

    _glanceController =
        AnimationController(vsync: this, duration: _kGlanceTransition)
          ..addStatusListener((status) {
            if (!mounted) return;
            if (status == AnimationStatus.completed) {
              _glanceHoldTimer?.cancel();
              _glanceHoldTimer = Timer(_kGlanceHold, () {
                if (!mounted) return;
                if (_canRunIdle && _activeReaction == null) {
                  _glanceController.reverse();
                } else {
                  _glanceController.value = 0;
                  _idleGlanceInProgress = false;
                }
              });
            } else if (status == AnimationStatus.dismissed &&
                _idleGlanceInProgress) {
              _idleGlanceInProgress = false;
              _scheduleNextIdle();
            }
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    final ticker = TickerMode.valuesOf(context).enabled;
    final changed =
        !_depsInitialized ||
        disabled != _animationsDisabled ||
        ticker != _tickerEnabled;
    _depsInitialized = true;
    _animationsDisabled = disabled;
    _tickerEnabled = ticker;

    if (disabled || !ticker) {
      _haltAllMotion();
    } else if (changed) {
      _scheduleNextIdle();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedRecehMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldTick = oldWidget.localReactionEvent?.tick ?? 0;
    final nextEvent = widget.localReactionEvent;
    if (nextEvent != null && nextEvent.tick != oldTick) {
      _triggerReaction(nextEvent.kind);
    }

    if (oldWidget.mood != widget.mood ||
        oldWidget.enableIdleBehavior != widget.enableIdleBehavior) {
      _cancelIdle();
      if (_isBlinking) {
        _isBlinking = false;
      }
      _scheduleNextIdle();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    if (!_isAppResumed) {
      _cancelIdle();
      if (_isBlinking && mounted) {
        setState(() => _isBlinking = false);
      }
    } else {
      _scheduleNextIdle();
    }
  }

  @override
  void dispose() {
    _cancelIdle();
    WidgetsBinding.instance.removeObserver(this);
    _reactionController.dispose();
    _glanceController.dispose();
    super.dispose();
  }

  void _cancelIdle() {
    _idleTimer?.cancel();
    _idleTimer = null;
    _blinkEndTimer?.cancel();
    _blinkEndTimer = null;
    _glanceHoldTimer?.cancel();
    _glanceHoldTimer = null;
    _idleGlanceInProgress = false;
    _glanceController.stop();
    _glanceController.value = 0;
  }

  void _haltAllMotion() {
    _cancelIdle();
    _reactionController.stop();
    _reactionController.value = 0;
    _activeReaction = null;
    _isBlinking = false;
  }

  void _scheduleNextIdle() {
    _idleTimer?.cancel();
    _idleTimer = null;
    if (!_canRunIdle || _activeReaction != null || _idleGlanceInProgress) {
      return;
    }

    final delay = widget.mood == MascotMood.smile
        ? _kSmileIdleIntervals[_idleStep % _kSmileIdleIntervals.length]
        : _kCalmBlinkInterval;

    _idleTimer = Timer(delay, () {
      _idleTimer = null;
      if (!mounted || !_canRunIdle || _activeReaction != null) return;

      final doGlance = widget.mood == MascotMood.smile && _idleStep.isOdd;
      _idleStep += 1;

      if (doGlance) {
        _idleGlanceInProgress = true;
        _glanceDir = _glanceRightNext ? 1.0 : -1.0;
        _glanceRightNext = !_glanceRightNext;
        _glanceController.forward(from: 0);
      } else {
        setState(() => _isBlinking = true);
        _blinkEndTimer?.cancel();
        _blinkEndTimer = Timer(_kBlinkDuration, () {
          _blinkEndTimer = null;
          if (!mounted) return;
          setState(() => _isBlinking = false);
          _scheduleNextIdle();
        });
      }
    });
  }

  void _triggerReaction(MascotReactionKind kind) {
    if (_animationsDisabled || !_tickerEnabled) {
      _haltAllMotion();
      return;
    }
    _cancelIdle();
    if (_isBlinking) {
      _isBlinking = false;
    }
    final duration = switch (kind) {
      MascotReactionKind.saveNod => const Duration(milliseconds: 380),
      MascotReactionKind.tapHop => const Duration(milliseconds: 360),
      MascotReactionKind.milestoneBurst => const Duration(milliseconds: 650),
    };
    _activeReaction = kind;
    _reactionController.duration = duration;
    _reactionController.forward(from: 0);
  }

  ({double dy, double scaleX, double scaleY, double rotation}) _samplePose(
    double s,
  ) {
    final t = _reactionController.value;
    switch (_activeReaction) {
      case MascotReactionKind.saveNod:
        if (t < 0.45) {
          final u = Curves.easeOutCubic.transform(t / 0.45);
          return (
            dy: 3.2 * s * u,
            scaleX: 1.0 + 0.06 * u,
            scaleY: 1.0 + 0.06 * u,
            rotation: 0.06 * u,
          );
        }
        if (t < 0.72) {
          final u = Curves.easeInOutCubic.transform((t - 0.45) / 0.27);
          return (
            dy: (3.2 - 4.4 * u) * s,
            scaleX: 1.06 - 0.03 * u,
            scaleY: 1.06 - 0.03 * u,
            rotation: 0.06 - 0.08 * u,
          );
        }
        final u = Curves.easeOutCubic.transform((t - 0.72) / 0.28);
        return (
          dy: -1.2 * (1 - u) * s,
          scaleX: 1.03 - 0.03 * u,
          scaleY: 1.03 - 0.03 * u,
          rotation: -0.02 * (1 - u),
        );
      case MascotReactionKind.tapHop:
        if (t < 0.18) {
          final u = Curves.easeOutQuad.transform(t / 0.18);
          return (
            dy: 1.5 * s * u,
            scaleX: 1.0 + 0.06 * u,
            scaleY: 1.0 - 0.07 * u,
            rotation: 0,
          );
        }
        if (t < 0.58) {
          final u = Curves.easeOutCubic.transform((t - 0.18) / 0.40);
          return (
            dy: (1.5 - 7.5 * u) * s,
            scaleX: 1.06 - 0.09 * u,
            scaleY: 0.93 + 0.13 * u,
            rotation: 0,
          );
        }
        final u = Curves.easeInOutCubic.transform((t - 0.58) / 0.42);
        return (
          dy: -6.0 * (1 - u) * s,
          scaleX: 0.97 + 0.03 * u,
          scaleY: 1.06 - 0.06 * u,
          rotation: 0,
        );
      case MascotReactionKind.milestoneBurst:
        if (t < 0.36) {
          final u = Curves.easeOutCubic.transform(t / 0.36);
          return (
            dy: -4.0 * s * u,
            scaleX: 1.0 + 0.03 * u,
            scaleY: 1.0 + 0.05 * u,
            rotation: 0,
          );
        }
        if (t < 0.72) {
          final u = Curves.easeInOutCubic.transform((t - 0.36) / 0.36);
          return (
            dy: -4.0 * (1 - u) * s,
            scaleX: 1.03 - 0.03 * u,
            scaleY: 1.05 - 0.05 * u,
            rotation: 0,
          );
        }
        return (dy: 0, scaleX: 1.0, scaleY: 1.0, rotation: 0);
      case null:
        return (dy: 0, scaleX: 1.0, scaleY: 1.0, rotation: 0);
    }
  }

  double _sampleGlance() {
    final raw = _glanceController.value;
    if (raw == 0) return 0;
    final eased = _glanceController.status == AnimationStatus.reverse
        ? Curves.easeInOutCubic.transform(raw)
        : Curves.easeOutCubic.transform(raw);
    return eased * _glanceDir;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reactToSaves) {
      ref.listen<MascotReactionEvent>(mascotReactionTickProvider, (prev, next) {
        if (prev == null || next.tick == prev.tick) return;
        _triggerReaction(next.kind);
      });
    }

    final colors = context.appColors;
    final s = widget.size / _kCoinViewBox;
    final paddedSize = _kPaddedViewBox * s;

    return OverflowBox(
      minWidth: paddedSize,
      maxWidth: paddedSize,
      minHeight: paddedSize,
      maxHeight: paddedSize,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_reactionController, _glanceController]),
          builder: (context, _) {
            final pose = _samplePose(s);
            final glanceAmount = _sampleGlance();
            final painter = RecehPainter(
              mood: widget.mood,
              coinColor: colors.coin,
              edgeColor: colors.coinEdge,
              inkColor: colors.coinInk,
              canvasMargin: _kCanvasMargin,
              isBlinking: _isBlinking,
              glanceAmount: glanceAmount,
              activeReaction: _activeReaction,
              reactionProgress: _reactionController.value,
            );
            return CustomPaint(
              size: Size(paddedSize, paddedSize),
              painter: _PosedRecehPainter(
                inner: painter,
                dy: pose.dy,
                scaleX: pose.scaleX,
                scaleY: pose.scaleY,
                rotation: pose.rotation,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PosedRecehPainter extends CustomPainter {
  _PosedRecehPainter({
    required this.inner,
    required this.dy,
    required this.scaleX,
    required this.scaleY,
    required this.rotation,
  });

  final RecehPainter inner;
  final double dy;
  final double scaleX;
  final double scaleY;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / (inner.canvasMargin * 2 + _kCoinViewBox);
    final pivotX = (inner.canvasMargin + 24) * s;
    final pivotY = (inner.canvasMargin + 24) * s;

    canvas.save();
    canvas.translate(pivotX, pivotY + dy);
    if (rotation != 0) canvas.rotate(rotation);
    if (scaleX != 1.0 || scaleY != 1.0) canvas.scale(scaleX, scaleY);
    canvas.translate(-pivotX, -pivotY);
    inner.paintBody(canvas, s);
    canvas.restore();

    inner.paintUnposedExtras(canvas, s);
  }

  @override
  bool shouldRepaint(covariant _PosedRecehPainter oldDelegate) {
    return oldDelegate.dy != dy ||
        oldDelegate.scaleX != scaleX ||
        oldDelegate.scaleY != scaleY ||
        oldDelegate.rotation != rotation ||
        inner.shouldRepaint(oldDelegate.inner);
  }
}

class RecehPainter extends CustomPainter {
  RecehPainter({
    required this.mood,
    required this.coinColor,
    required this.edgeColor,
    required this.inkColor,
    this.canvasMargin = 0.0,
    this.isBlinking = false,
    this.glanceAmount = 0.0,
    this.activeReaction,
    this.reactionProgress = 0.0,
  });

  final MascotMood mood;
  final Color coinColor;
  final Color edgeColor;
  final Color inkColor;
  final double canvasMargin;
  final bool isBlinking;
  final double glanceAmount;
  final MascotReactionKind? activeReaction;
  final double reactionProgress;

  static const _sweatFill = Color(0xFF7FD4FF);
  static const _sweatStroke = Color(0xFF2B6EA6);
  static const _miniCoinTargets = <({double dx, double dy, double r})>[
    (dx: -29, dy: -16, r: 3.5),
    (dx: 29, dy: -17, r: 3.8),
    (dx: -16, dy: -34, r: 3.0),
    (dx: 16, dy: -34, r: 3.2),
    (dx: 31, dy: 2, r: 3.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / (_kCoinViewBox + canvasMargin * 2);
    paintBody(canvas, s);
    paintUnposedExtras(canvas, s);
  }

  void paintBody(Canvas canvas, double s) {
    canvas.save();
    canvas.translate(canvasMargin * s, canvasMargin * s);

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

    canvas.restore();
  }

  void paintUnposedExtras(Canvas canvas, double s) {
    canvas.save();
    canvas.translate(canvasMargin * s, canvasMargin * s);

    if (activeReaction == MascotReactionKind.saveNod && reactionProgress > 0) {
      final alpha = reactionProgress < 0.72
          ? 0.65
          : 0.65 * (1.0 - (reactionProgress - 0.72) / 0.28);
      final nodPaint = Paint()
        ..color = Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round;
      // Offset 3-4 units past the coin rim so arcs never touch the border.
      final leftArc = Path()
        ..moveTo(3.5 * s, 12.5 * s)
        ..quadraticBezierTo(5.0 * s, 8.2 * s, 9.2 * s, 7.6 * s);
      final rightArc = Path()
        ..moveTo(44.5 * s, 12.5 * s)
        ..quadraticBezierTo(43.0 * s, 8.2 * s, 38.8 * s, 7.6 * s);
      canvas.drawPath(leftArc, nodPaint);
      canvas.drawPath(rightArc, nodPaint);
    }

    if (activeReaction == MascotReactionKind.tapHop &&
        reactionProgress > 0.14 &&
        reactionProgress < 0.78) {
      final alpha = 0.55 * (1.0 - (reactionProgress - 0.14).abs() / 0.64);
      final hopPaint = Paint()
        ..color = Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(15 * s, 49 * s), Offset(21 * s, 49 * s), hopPaint);
      canvas.drawLine(Offset(27 * s, 49 * s), Offset(33 * s, 49 * s), hopPaint);
    }

    if (mood == MascotMood.sleepy && activeReaction == null) {
      _paintSleepZs(canvas, s);
    }

    if (activeReaction == MascotReactionKind.milestoneBurst &&
        reactionProgress > 0) {
      _paintBurstCoins(canvas, s, reactionProgress);
    }

    canvas.restore();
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
    final cheekAlpha = mood == MascotMood.sleepy ? 0.45 : 0.7;
    final cheekPaint = Paint()
      ..color = const Color(0xFFE8896B).withValues(alpha: cheekAlpha);
    canvas.drawCircle(Offset(14 * s, 27 * s), 2.4 * s, cheekPaint);
    canvas.drawCircle(Offset(34 * s, 27 * s), 2.4 * s, cheekPaint);
  }

  void _paintEyes(Canvas canvas, double s, Paint stroke, Paint fill) {
    if (isBlinking &&
        (mood == MascotMood.smile ||
            mood == MascotMood.flat ||
            mood == MascotMood.oops)) {
      final leftEye = Path()
        ..moveTo(15.5 * s, 21.5 * s)
        ..quadraticBezierTo(18 * s, 22.8 * s, 20.5 * s, 21.5 * s);
      final rightEye = Path()
        ..moveTo(27.5 * s, 21.5 * s)
        ..quadraticBezierTo(30 * s, 22.8 * s, 32.5 * s, 21.5 * s);
      canvas.drawPath(leftEye, stroke);
      canvas.drawPath(rightEye, stroke);
      return;
    }

    if (activeReaction == MascotReactionKind.saveNod) {
      final leftEye = Path()
        ..moveTo(15.5 * s, 21.5 * s)
        ..cubicTo(16.8 * s, 19.6 * s, 19.2 * s, 19.6 * s, 20.5 * s, 21.5 * s);
      final rightEye = Path()
        ..moveTo(27.5 * s, 21.5 * s)
        ..cubicTo(28.8 * s, 19.6 * s, 31.2 * s, 19.6 * s, 32.5 * s, 21.5 * s);
      canvas.drawPath(leftEye, stroke);
      canvas.drawPath(rightEye, stroke);
      return;
    }

    final browStroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round;

    switch (mood) {
      case MascotMood.sleepy:
        // Softly drooping outer brows convey gentle fatigue, not frustration.
        canvas.drawLine(
          Offset(15 * s, 18.6 * s),
          Offset(20.5 * s, 17.6 * s),
          browStroke..strokeWidth = 1.8 * s,
        );
        canvas.drawLine(
          Offset(33 * s, 18.6 * s),
          Offset(27.5 * s, 17.6 * s),
          browStroke..strokeWidth = 1.8 * s,
        );
        final leftEye = Path()
          ..moveTo(15.5 * s, 21.5 * s)
          ..quadraticBezierTo(18 * s, 23.3 * s, 20.5 * s, 21.5 * s);
        final rightEye = Path()
          ..moveTo(27.5 * s, 21.5 * s)
          ..quadraticBezierTo(30 * s, 23.3 * s, 32.5 * s, 21.5 * s);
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
      case MascotMood.flat:
        canvas.drawLine(
          Offset(15 * s, 17.0 * s),
          Offset(20 * s, 16.2 * s),
          browStroke,
        );
        canvas.drawLine(
          Offset(33 * s, 17.0 * s),
          Offset(28 * s, 16.2 * s),
          browStroke,
        );
        canvas.drawCircle(Offset(18 * s, 21 * s), 2.2 * s, fill);
        canvas.drawCircle(Offset(30 * s, 21 * s), 2.2 * s, fill);
      case MascotMood.oops:
        canvas.drawLine(
          Offset(15 * s, 16.2 * s),
          Offset(20 * s, 14.9 * s),
          browStroke,
        );
        canvas.drawLine(
          Offset(33 * s, 16.2 * s),
          Offset(28 * s, 14.9 * s),
          browStroke,
        );
        canvas.drawCircle(Offset(18 * s, 21 * s), 2.6 * s, fill);
        canvas.drawCircle(Offset(30 * s, 21 * s), 2.6 * s, fill);
        final glint = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(17.2 * s, 20.1 * s), 0.85 * s, glint);
        canvas.drawCircle(Offset(29.2 * s, 20.1 * s), 0.85 * s, glint);
      case MascotMood.smile:
        final shiftX = glanceAmount * 2.2 * s;
        canvas.drawCircle(Offset(18 * s + shiftX, 21 * s), 2.2 * s, fill);
        canvas.drawCircle(Offset(30 * s + shiftX, 21 * s), 2.2 * s, fill);
    }
  }

  void _paintMouth(Canvas canvas, double s, Paint stroke) {
    if (activeReaction == MascotReactionKind.saveNod) {
      final mouth = Path()
        ..moveTo(16.5 * s, 27.5 * s)
        ..quadraticBezierTo(24 * s, 33.5 * s, 31.5 * s, 27.5 * s);
      canvas.drawPath(mouth, stroke);
      return;
    }

    switch (mood) {
      case MascotMood.smile:
        final g = glanceAmount;
        final absG = g.abs();
        final mouth = Path()
          ..moveTo((17 + 0.9 * absG) * s, (28 + 0.2 * absG) * s)
          ..quadraticBezierTo(
            (24 + 1.4 * g) * s,
            (33.4 - 1.0 * absG) * s,
            (31 + 0.5 * absG) * s,
            (28 - 0.5 * g) * s,
          );
        canvas.drawPath(mouth, stroke);
      case MascotMood.wink:
        final mouth = Path()
          ..moveTo(17.5 * s, 28 * s)
          ..quadraticBezierTo(25 * s, 32.8 * s, 31.5 * s, 27.5 * s);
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
        final wavyStroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1 * s
          ..strokeCap = StrokeCap.round;
        final mouth = Path()
          ..moveTo(18 * s, 29.5 * s)
          ..quadraticBezierTo(21 * s, 28.4 * s, 24 * s, 29.5 * s)
          ..quadraticBezierTo(27 * s, 30.6 * s, 30 * s, 29.5 * s);
        canvas.drawPath(mouth, wavyStroke);
      case MascotMood.oops:
        canvas.drawCircle(Offset(24 * s, 29.6 * s), 2.8 * s, stroke);
      case MascotMood.sleepy:
        final thinStroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s
          ..strokeCap = StrokeCap.round;
        final mouth = Path()
          ..moveTo(20.5 * s, 29.5 * s)
          ..quadraticBezierTo(24 * s, 28.6 * s, 27.5 * s, 29.5 * s);
        canvas.drawPath(mouth, thinStroke);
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
      case MascotMood.flat:
        _paintSweatDrop(canvas, s, cx: 35.5, topY: 11.5, scale: 1.0);
      case MascotMood.oops:
        _paintSweatDrop(canvas, s, cx: 36.0, topY: 10.5, scale: 1.04);
      case MascotMood.smile:
      case MascotMood.sleepy:
      case MascotMood.wink:
        break;
    }
  }

  void _paintSweatDrop(
    Canvas canvas,
    double s, {
    required double cx,
    required double topY,
    required double scale,
  }) {
    final w = 2.7 * scale;
    final bodyY = topY + 5.8 * scale;
    final path = Path()
      ..moveTo(cx * s, topY * s)
      ..cubicTo(
        (cx - w * 0.78) * s,
        (topY + 3.3 * scale) * s,
        (cx - w) * s,
        (bodyY - 1.1 * scale) * s,
        (cx - w) * s,
        bodyY * s,
      )
      ..arcToPoint(
        Offset((cx + w) * s, bodyY * s),
        radius: Radius.circular(w * s),
        clockwise: false,
      )
      ..cubicTo(
        (cx + w) * s,
        (bodyY - 1.1 * scale) * s,
        (cx + w * 0.78) * s,
        (topY + 3.3 * scale) * s,
        cx * s,
        topY * s,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = _sweatFill);
    canvas.drawPath(
      path,
      Paint()
        ..color = _sweatStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3 * s
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _paintSleepZs(Canvas canvas, double s) {
    void drawZ(double x, double y, double size, double alpha) {
      final p = Path()
        ..moveTo(x * s, y * s)
        ..lineTo((x + size) * s, y * s)
        ..lineTo(x * s, (y + size * 1.1) * s)
        ..lineTo((x + size) * s, (y + size * 1.1) * s);
      canvas.drawPath(
        p,
        Paint()
          ..color = Colors.white.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, 1.35 * (size / 5.0)) * s
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    drawZ(40.5, 3.0, 5.2, 0.74);
    drawZ(46.2, -3.5, 3.8, 0.54);
  }

  void _paintBurstCoins(Canvas canvas, double s, double t) {
    final eased = Curves.easeOutCubic.transform(t);
    final alpha = t < 0.65 ? 1.0 : (1.0 - (t - 0.65) / 0.35).clamp(0.0, 1.0);
    final fill = Paint()..color = coinColor.withValues(alpha: alpha);
    final stroke = Paint()
      ..color = edgeColor.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25 * s;

    for (final c in _miniCoinTargets) {
      // Launch from outside the coin rim so coins never cover the face mid-hop.
      final progress = 0.72 + 0.28 * eased;
      final x = (24 + c.dx * progress) * s;
      final y = (24 + c.dy * progress + 4.0 * t * t) * s;
      final center = Offset(x, y);
      final r = c.r * s * (0.72 + 0.28 * eased);
      canvas.drawCircle(center, r, fill);
      canvas.drawCircle(center, r, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant RecehPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.coinColor != coinColor ||
        oldDelegate.edgeColor != edgeColor ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.canvasMargin != canvasMargin ||
        oldDelegate.isBlinking != isBlinking ||
        oldDelegate.glanceAmount != glanceAmount ||
        oldDelegate.activeReaction != activeReaction ||
        oldDelegate.reactionProgress != reactionProgress;
  }
}
