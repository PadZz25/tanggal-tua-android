import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/summary.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';

class CategoryDonutChart extends StatefulWidget {
  const CategoryDonutChart({
    super.key,
    required this.range,
    required this.totalExpense,
    required this.byCategory,
    required this.categoryMap,
    required this.onSelectCategory,
  });

  final PeriodRange range;
  final int totalExpense;
  final List<CategoryTotal> byCategory;
  final Map<String, CategoryRecord> categoryMap;
  final ValueChanged<String> onSelectCategory;

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart>
    with SingleTickerProviderStateMixin {
  static const _size = 180.0;
  static const _strokeWidth = 26.0;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) &&
        _controller.value == 1 &&
        widget.totalExpense > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant CategoryDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.range != widget.range ||
        oldWidget.totalExpense != widget.totalExpense) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else if (widget.totalExpense > 0) {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    if (widget.totalExpense <= 0 || widget.byCategory.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              UiStrings.summaryCategoryTitle,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                UiStrings.summaryNoExpense,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.muted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final slices = [
      for (final item in widget.byCategory)
        (
          item: item,
          color: colors.chartColorForCategory(item.categoryId),
        ),
    ];
    final semanticSummary = widget.byCategory
        .map(
          (item) =>
              '${widget.categoryMap[item.categoryId]?.name ?? 'Lainnya'} ${item.percent}%',
        )
        .join(', ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            UiStrings.summaryCategoryTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Semantics(
              label: 'Pengeluaran ${widget.range.label}: $semanticSummary',
              excludeSemantics: true,
              child: SizedBox(
                width: _size,
                height: _size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => CustomPaint(
                          size: const Size(_size, _size),
                          painter: _DonutPainter(
                            slices: slices,
                            total: widget.totalExpense,
                            strokeWidth: _strokeWidth,
                            separatorColor: colors.surface,
                            progress: Curves.easeOutCubic.transform(
                              _controller.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          UiStrings.summaryTotalExpense,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatHeroShort(widget.totalExpense),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: colors.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < slices.length; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.borderSoft),
            _DonutLegendRow(
              item: slices[i].item,
              color: slices[i].color,
              category: widget.categoryMap[slices[i].item.categoryId],
              onTap: () => widget.onSelectCategory(slices[i].item.categoryId),
            ),
          ],
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.slices,
    required this.total,
    required this.strokeWidth,
    required this.separatorColor,
    required this.progress,
  });

  final List<({CategoryTotal item, Color color})> slices;
  final int total;
  final double strokeWidth;
  final Color separatorColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final sweepTotal = math.pi * 2 * progress;
    var startAngle = -math.pi / 2;
    final boundaryAngles = <double>[];

    for (final slice in slices) {
      final sliceSweep = (slice.item.amount / total) * sweepTotal;
      if (sliceSweep <= 0) continue;
      paint.color = slice.color;
      canvas.drawArc(rect, startAngle, sliceSweep, false, paint);
      boundaryAngles.add(startAngle);
      startAngle += sliceSweep;
    }

    if (slices.length > 1 && progress > 0.05) {
      final sepPaint = Paint()
        ..color = separatorColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      final innerR = radius - strokeWidth / 2 - 1;
      final outerR = radius + strokeWidth / 2 + 1;
      for (final angle in boundaryAngles) {
        final dx = math.cos(angle);
        final dy = math.sin(angle);
        canvas.drawLine(
          center + Offset(dx * innerR, dy * innerR),
          center + Offset(dx * outerR, dy * outerR),
          sepPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.total != total ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.separatorColor != separatorColor ||
        oldDelegate.progress != progress ||
        !listEquals(
          oldDelegate.slices.map((s) => s.item).toList(),
          slices.map((s) => s.item).toList(),
        ) ||
        !listEquals(
          oldDelegate.slices.map((s) => s.color).toList(),
          slices.map((s) => s.color).toList(),
        );
  }
}

class _DonutLegendRow extends StatelessWidget {
  const _DonutLegendRow({
    required this.item,
    required this.color,
    required this.category,
    required this.onTap,
  });

  final CategoryTotal item;
  final Color color;
  final CategoryRecord? category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final catName = category?.name ?? 'Lainnya';

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              CategoryIconBadge(category: category, size: 32, iconSize: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  catName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatShort(item.amount),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 38,
                child: Text(
                  '${item.percent}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
