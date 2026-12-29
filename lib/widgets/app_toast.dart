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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toast = ref.watch(toastProvider);
    if (toast == null) return const SizedBox.shrink();

    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final undoColor = isDark ? const Color(0xFF7A4300) : colors.coin;
    final hasUndo = toast.onUndo != null;

    return Positioned(
      left: 20,
      right: 20,
      bottom: bottomOffset,
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: hasUndo
              ? const EdgeInsets.fromLTRB(16, 6, 8, 6)
              : const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: colors.ink,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.borderControl),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  toast.message,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.bg,
                    height: 1.3,
                  ),
                ),
              ),
              if (hasUndo) ...[
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    foregroundColor: undoColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: () =>
                      ref.read(toastProvider.notifier).triggerUndo(),
                  child: Text(toast.undoLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
