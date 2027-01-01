import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';

class QuickChips extends StatelessWidget {
  const QuickChips({
    super.key,
    required this.topTemplates,
    required this.onTapTemplate,
    required this.onAddTemplate,
  });

  final List<TemplateRecord> topTemplates;
  final ValueChanged<TemplateRecord> onTapTemplate;
  final VoidCallback onAddTemplate;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      children: [
        Expanded(
          child: Stack(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 20, right: 12),
                child: Row(
                  children: [
                    for (var i = 0; i < topTemplates.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      _QuickTemplateChip(
                        template: topTemplates[i],
                        onTap: () => onTapTemplate(topTemplates[i]),
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 16,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [colors.bg.withValues(alpha: 0), colors.bg],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 20),
          child: _AddTemplateButton(onTap: onAddTemplate),
        ),
      ],
    );
  }
}

class _QuickTemplateChip extends StatelessWidget {
  const _QuickTemplateChip({
    required this.template,
    required this.onTap,
  });

  final TemplateRecord template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(22);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                template.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                formatShort(template.amount),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddTemplateButton extends StatelessWidget {
  const _AddTemplateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      button: true,
      label: 'Tambah template catat cepat',
      child: Tooltip(
        message: 'Tambah template catat cepat',
        child: SizedBox(
          width: 44,
          height: 44,
          child: CustomPaint(
            painter: _DashedCirclePainter(color: colors.borderControl),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(
                child: Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - 1) / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    const dashCount = 16;
    const sweepStep = (2 * math.pi) / dashCount;
    const dashSweep = sweepStep * 0.56;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * sweepStep, dashSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
