import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../domain/models.dart';
import '../domain/money.dart';
import '../theme/app_theme.dart';

String formatSavedToastMessage(TransactionRecord tx) {
  final formattedDelta = tx.type == TransactionType.income
      ? '+${formatShort(tx.amount)}'
      : formatShort(-tx.amount);
  return 'Tersimpan · ${tx.note} $formattedDelta';
}

class AppToastOverlay extends ConsumerWidget {
  const AppToastOverlay({
    super.key,
    required this.bottomOffset,
  });

  final double bottomOffset;

  int _measureLineCount({
    required String text,
    required TextStyle style,
    required TextScaler textScaler,
    required double maxWidth,
  }) {
    if (maxWidth <= 0) return 1;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    final count = painter.computeLineMetrics().length;
    painter.dispose();
    return count;
  }

  double _measureWidth({
    required String text,
    required TextStyle style,
    required TextScaler textScaler,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only render on the top route so pushed screens do not duplicate the overlay.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }

    final toast = ref.watch(toastProvider);
    if (toast == null) return const SizedBox.shrink();

    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final undoColor = isDark ? const Color(0xFF7A4300) : colors.coin;
    final hasUndo = toast.onUndo != null;
    final textScaler = MediaQuery.textScalerOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    final undoTextStyle = const TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 14,
      fontWeight: FontWeight.w800,
    );

    Widget buildUndoButton({bool shrinkWrap = false}) {
      return TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          tapTargetSize: shrinkWrap
              ? MaterialTapTargetSize.shrinkWrap
              : MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: undoColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: undoTextStyle,
        ),
        onPressed: () => ref.read(toastProvider.notifier).triggerUndo(),
        child: Text(toast.undoLabel),
      );
    }

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomOffset,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final messageStyleRow = TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: colors.bg,
            height: 1.28,
          );

          final undoWidth = hasUndo
              ? math.max(
                  44.0,
                  _measureWidth(
                        text: toast.undoLabel,
                        style: undoTextStyle,
                        textScaler: textScaler,
                      ) +
                      24.0,
                )
              : 0.0;
          final sideBySideTextWidth =
              constraints.maxWidth - 26.0 - (hasUndo ? undoWidth + 8.0 : 0.0);
          final useStacked =
              hasUndo &&
              _measureLineCount(
                    text: toast.message,
                    style: messageStyleRow,
                    textScaler: textScaler,
                    maxWidth: sideBySideTextWidth,
                  ) >
                  3;

          return Semantics(
            liveRegion: true,
            child: Container(
              padding: useStacked
                  ? const EdgeInsets.fromLTRB(14, 10, 10, 4)
                  : (hasUndo
                        ? const EdgeInsets.fromLTRB(16, 6, 8, 6)
                        : const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          )),
              decoration: BoxDecoration(
                color: colors.ink,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.borderControl),
              ),
              child: useStacked
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: math.min(148.0, screenHeight * 0.20),
                          ),
                          child: SingleChildScrollView(
                            child: Text(
                              toast.message,
                              style: messageStyleRow.copyWith(height: 1.24),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: buildUndoButton(shrinkWrap: true),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: hasUndo
                              ? Text(
                                  toast.message,
                                  style: messageStyleRow,
                                )
                              : ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: screenHeight * 0.28,
                                  ),
                                  child: SingleChildScrollView(
                                    child: Text(
                                      toast.message,
                                      style: messageStyleRow,
                                    ),
                                  ),
                                ),
                        ),
                        if (hasUndo) ...[
                          const SizedBox(width: 8),
                          buildUndoButton(),
                        ],
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}
