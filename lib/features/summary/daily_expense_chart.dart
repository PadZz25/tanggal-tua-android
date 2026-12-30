import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/money.dart';
import '../../domain/summary.dart';
import '../../theme/app_theme.dart';

const Set<int> _monthLabeledDays = {1, 5, 10, 15, 20, 25, 30};

String formatDailyChartCaption(DailyTotal item) {
  return '${formatWeekdayShortDate(item.date)} · ${formatHeroShort(item.expense)}';
}

String _pickInitialSelectedDate(List<DailyTotal> dailyTotals, String today) {
  for (final d in dailyTotals) {
    if (d.date == today) return d.date;
  }
  if (dailyTotals.isEmpty) return '';
  var maxItem = dailyTotals.first;
  for (final item in dailyTotals) {
    if (item.expense > maxItem.expense) maxItem = item;
  }
  return maxItem.date;
}

class DailyExpenseChart extends StatefulWidget {
  const DailyExpenseChart({
    super.key,
    required this.kind,
    required this.today,
    required this.dailyTotals,
  });

  final PeriodKind kind;
  final String today;
  final List<DailyTotal> dailyTotals;

  @override
  State<DailyExpenseChart> createState() => _DailyExpenseChartState();
}

class _DailyExpenseChartState extends State<DailyExpenseChart> {
  static const _chartHeight = 156.0;
  static const _labelHeight = 20.0;
  late String _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = _pickInitialSelectedDate(widget.dailyTotals, widget.today);
  }

  @override
  void didUpdateWidget(covariant DailyExpenseChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final stillPresent = widget.dailyTotals.any((d) => d.date == _selectedDate);
    if (!stillPresent ||
        oldWidget.kind != widget.kind ||
        oldWidget.today != widget.today ||
        oldWidget.dailyTotals.length != widget.dailyTotals.length ||
        (widget.dailyTotals.isNotEmpty &&
            oldWidget.dailyTotals.isNotEmpty &&
            oldWidget.dailyTotals.first.date !=
                widget.dailyTotals.first.date)) {
      _selectedDate = _pickInitialSelectedDate(
        widget.dailyTotals,
        widget.today,
      );
    }
  }

  void _selectAtDx(double dx, double width) {
    if (widget.dailyTotals.isEmpty || width <= 0) return;
    final count = widget.dailyTotals.length;
    final index = ((dx / width) * count).floor().clamp(0, count - 1);
    final nextDate = widget.dailyTotals[index].date;
    if (nextDate != _selectedDate) {
      setState(() => _selectedDate = nextDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final selectedItem = widget.dailyTotals.isEmpty
        ? null
        : widget.dailyTotals.firstWhere(
            (d) => d.date == _selectedDate,
            orElse: () => widget.dailyTotals.first,
          );
    final maxExpense = widget.dailyTotals.fold<int>(
      1,
      (m, d) => d.expense > m ? d.expense : m,
    );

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
            UiStrings.summaryDailyTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Horizontal drag only so vertical ListView scrolling stays untouched.
                onTapUp: (d) => _selectAtDx(d.localPosition.dx, width),
                onHorizontalDragStart: (d) =>
                    _selectAtDx(d.localPosition.dx, width),
                onHorizontalDragUpdate: (d) =>
                    _selectAtDx(d.localPosition.dx, width),
                child: Column(
                  children: [
                    RepaintBoundary(
                      child: SizedBox(
                        width: width,
                        height: _chartHeight - _labelHeight,
                        child: CustomPaint(
                          key: const ValueKey('daily_expense_canvas'),
                          painter: _DailyBarsPainter(
                            kind: widget.kind,
                            today: widget.today,
                            selectedDate: _selectedDate,
                            dailyTotals: widget.dailyTotals,
                            maxExpense: maxExpense,
                            primaryColor: colors.primary,
                            primaryTint: colors.primaryTint,
                            mutedColor: colors.muted,
                            inkColor: colors.ink,
                            borderColor: colors.border,
                            borderSoftColor: colors.borderSoft,
                            surfaceColor: colors.surface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 14,
                      child: Row(
                        children: [
                          for (final item in widget.dailyTotals)
                            Expanded(
                              child: Center(
                                child: Text(
                                  _axisLabelFor(item.date),
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.visible,
                                  style: TextStyle(
                                    fontSize: 10,
                                    height: 1.0,
                                    fontWeight:
                                        (item.date == widget.today ||
                                            item.date == _selectedDate)
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: item.date == widget.today
                                        ? colors.primary
                                        : (item.date == _selectedDate
                                              ? colors.ink
                                              : colors.muted),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (selectedItem != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                formatDailyChartCaption(selectedItem),
                key: const ValueKey('daily_chart_caption'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _axisLabelFor(String dateStr) {
    if (widget.kind == PeriodKind.week) {
      return daysShortId[getIsoWeekday(dateStr) - 1];
    }
    final day = parseDateParts(dateStr).day;
    return _monthLabeledDays.contains(day) ? '$day' : '';
  }
}

class _DailyBarsPainter extends CustomPainter {
  const _DailyBarsPainter({
    required this.kind,
    required this.today,
    required this.selectedDate,
    required this.dailyTotals,
    required this.maxExpense,
    required this.primaryColor,
    required this.primaryTint,
    required this.mutedColor,
    required this.inkColor,
    required this.borderColor,
    required this.borderSoftColor,
    required this.surfaceColor,
  });

  final PeriodKind kind;
  final String today;
  final String selectedDate;
  final List<DailyTotal> dailyTotals;
  final int maxExpense;
  final Color primaryColor;
  final Color primaryTint;
  final Color mutedColor;
  final Color inkColor;
  final Color borderColor;
  final Color borderSoftColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final count = dailyTotals.length;
    if (count == 0) return;

    final gap = kind == PeriodKind.week ? 8.0 : 2.0;
    final slotWidth = size.width / count;
    final barPaint = Paint()..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = inkColor;
    final futurePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = borderColor.withValues(alpha: 0.7);
    final usableHeight = size.height - 6;

    for (var i = 0; i < count; i++) {
      final item = dailyTotals[i];
      final isToday = item.date == today;
      final isFuture = item.date.compareTo(today) > 0;
      final isSelected = item.date == selectedDate;

      final availableWidth = math.max(2.0, slotWidth - gap);
      final barWidth = kind == PeriodKind.week
          ? math.min(28.0, availableWidth)
          : availableWidth;
      final left = i * slotWidth + (slotWidth - barWidth) / 2;

      if (isFuture) {
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, 4, barWidth, usableHeight),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        );
        _drawDashedRRect(canvas, rect, futurePaint);
        if (isSelected) {
          canvas.drawRRect(rect.inflate(1.5), ringPaint);
        }
        continue;
      }

      if (item.expense > 0) {
        final ratio = (item.expense / maxExpense).clamp(0.08, 1.0);
        final barHeight = usableHeight * ratio;
        final top = size.height - barHeight - 2;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, top, barWidth, barHeight),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        );
        barPaint.color = isToday
            ? primaryColor
            : (isSelected ? mutedColor : mutedColor.withValues(alpha: 0.85));
        canvas.drawRRect(rect, barPaint);
        if (isSelected) {
          canvas.drawRRect(rect.inflate(2.0), ringPaint);
        }
      } else {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - 6, barWidth, 4),
          const Radius.circular(999),
        );
        barPaint.color = isToday ? primaryTint : borderSoftColor;
        canvas.drawRRect(rect, barPaint);
        if (isSelected) {
          canvas.drawRRect(rect.inflate(1.5), ringPaint);
        }
      }
    }
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      const dash = 4.0;
      const space = 3.0;
      while (dist < metric.length) {
        final end = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dash + space;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DailyBarsPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.today != today ||
        oldDelegate.selectedDate != selectedDate ||
        oldDelegate.maxExpense != maxExpense ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.primaryTint != primaryTint ||
        oldDelegate.mutedColor != mutedColor ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderSoftColor != borderSoftColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        !listEquals(oldDelegate.dailyTotals, dailyTotals);
  }
}
