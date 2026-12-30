import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/savings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../../widgets/segmented_control.dart';
import '../goals/goal_detail_screen.dart';
import '../transactions/transaction_sheet.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  String? _buildQueryChipLabel(
    HistoryQueryFilter queryFilter,
    Map<String, CategoryRecord> catMap,
  ) {
    if (queryFilter.isEmpty) return null;
    final parts = <String>[];
    if (queryFilter.categoryId != null) {
      parts.add(catMap[queryFilter.categoryId]?.name ?? 'Kategori');
    }
    final start = queryFilter.startDate;
    final end = queryFilter.endDate;
    if (start != null && end != null) {
      parts.add(formatDateRangeLabel(start, end));
    } else if (start != null) {
      parts.add('Dari ${formatShortDate(start)}');
    } else if (end != null) {
      parts.add('Sampai ${formatShortDate(end)}');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final filter = ref.watch(historyFilterProvider);
    final queryFilter = ref.watch(historyQueryFilterProvider);
    final itemsAsync = ref.watch(historyListItemsProvider);
    final currentToday = ref.watch(todayProvider);
    final catMap = ref.watch(categoryMapProvider);
    final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));
    final chipLabel = _buildQueryChipLabel(queryFilter, catMap);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bg,
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Riwayat',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      Material(
                        color: colors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide(color: colors.borderControl),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => showTransactionSheet(context),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 17,
                                    color: colors.ink,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Tambah',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: colors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppSegmentedControl<HistoryFilter>(
                    variant: AppSegmentedVariant.primary,
                    segments: const [
                      (value: HistoryFilter.all, label: 'Semua'),
                      (value: HistoryFilter.expense, label: 'Keluar'),
                      (value: HistoryFilter.income, label: 'Masuk'),
                    ],
                    selected: filter,
                    onChanged: (next) => ref
                        .read(historyFilterProvider.notifier)
                        .setFilter(next),
                  ),
                  if (chipLabel != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        label: 'Hapus filter $chipLabel',
                        excludeSemantics: true,
                        child: Material(
                          color: colors.primaryTint,
                          shape: StadiumBorder(
                            side: BorderSide(color: colors.primary),
                          ),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: () => ref
                                .read(historyQueryFilterProvider.notifier)
                                .clear(),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      chipLabel,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: colors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: colors.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: itemsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat riwayat transaksi.',
                    style: TextStyle(color: colors.warmInk),
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 40,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: colors.border),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const RecehMascot(mood: MascotMood.smile, size: 48),
                            const SizedBox(height: 12),
                            Text(
                              UiStrings.emptyHistory,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colors.muted,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(44, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              onPressed: () => showTransactionSheet(context),
                              child: const Text('Catat transaksi'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  key: const PageStorageKey<String>('history_list'),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  addAutomaticKeepAlives: false,
                  itemCount: items.length,
                  itemBuilder: (ctx, index) {
                    final item = items[index];
                    return switch (item) {
                      HistoryDateHeader() => Padding(
                        padding: EdgeInsets.fromLTRB(
                          4,
                          item.hasTopGap ? 14 : 0,
                          4,
                          6,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                formatHistoryDayHeader(item.date, currentToday),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: colors.muted,
                                ),
                              ),
                            ),
                            if (item.dailyExpense > 0)
                              Text(
                                'Keluar ${formatShort(-item.dailyExpense)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: colors.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      HistoryTxItem() => _GroupedHistoryRow(
                        item: item,
                        category: item.tx.categoryId != null
                            ? catMap[item.tx.categoryId]
                            : null,
                        loadedGoalIds: loadedGoalIds,
                      ),
                    };
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupedHistoryRow extends StatelessWidget {
  const _GroupedHistoryRow({
    required this.item,
    required this.category,
    required this.loadedGoalIds,
  });

  final HistoryTxItem item;
  final CategoryRecord? category;
  final Set<String>? loadedGoalIds;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.vertical(
      top: item.isFirst ? const Radius.circular(24) : Radius.zero,
      bottom: item.isLast ? const Radius.circular(24) : Radius.zero,
    );
    final side = BorderSide(color: colors.border);

    return Material(
      color: colors.surface,
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border(
            left: side,
            right: side,
            top: item.isFirst ? side : BorderSide.none,
            bottom: item.isLast ? side : BorderSide.none,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!item.isFirst)
              Divider(height: 1, indent: 64, color: colors.borderSoft),
            _HistoryRow(
              tx: item.tx,
              category: category,
              borderRadius: radius,
              loadedGoalIds: loadedGoalIds,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({
    required this.tx,
    required this.category,
    required this.borderRadius,
    required this.loadedGoalIds,
  });

  final TransactionRecord tx;
  final CategoryRecord? category;
  final BorderRadius borderRadius;
  final Set<String>? loadedGoalIds;

  String _formatTimeHHMM(String isoString) {
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh.$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final isAdjustment = tx.type == TransactionType.adjustment;
    final isPositive =
        tx.type == TransactionType.income || (isAdjustment && tx.amount > 0);
    final isGoalLinked = isLinkedGoalTransaction(tx, loadedGoalIds);

    final absAmount = tx.amount.abs();
    final amountLabel = isPositive
        ? '+${formatShort(absAmount)}'
        : formatShort(-absAmount);
    final categoryLabel = isAdjustment
        ? 'Koreksi saldo'
        : (category?.name ?? 'Lainnya');
    final timeLabel = _formatTimeHHMM(tx.occurredAt);
    final subtitle = timeLabel.isNotEmpty
        ? '$categoryLabel · $timeLabel'
        : categoryLabel;

    void showLockedToast() {
      final goalId = tx.goalId;
      final canOpenGoal =
          goalId != null &&
          loadedGoalIds != null &&
          loadedGoalIds!.contains(goalId);
      ref.read(toastProvider.notifier).show(
        message: UiStrings.savingsLockedMessage,
        undoLabel: canOpenGoal ? 'Buka' : UiStrings.undoButton,
        onUndo: canOpenGoal
            ? () {
                if (context.mounted) {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GoalDetailScreen(goalId: goalId),
                    ),
                  );
                }
              }
            : null,
      );
    }

    Future<void> deleteRow() async {
      final currentGoalIds = safeLoadedGoalIds(ref.read(goalIdsProvider));
      if (isLinkedGoalTransaction(tx, currentGoalIds)) {
        showLockedToast();
        return;
      }
      final repo = ref.read(repositoryProvider);
      final toastNotifier = ref.read(toastProvider.notifier);
      await repo.deleteTransaction(tx.id);
      HapticFeedback.lightImpact();
      toastNotifier.show(
        message: 'Dihapus · ${tx.note}',
        onUndo: () => repo.restoreTransaction(tx),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: borderRadius,
              onTap: isGoalLinked
                  ? showLockedToast
                  : () => showTransactionSheet(context, existing: tx),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  child: Row(
                    children: [
                      CategoryIconBadge(
                        category: category,
                        isAdjustment: isAdjustment,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    tx.note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: colors.ink,
                                    ),
                                  ),
                                ),
                                if (isGoalLinked) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.primaryTint,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Tabungan',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        amountLabel,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isPositive ? colors.primary : colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: 'Hapus transaksi ${tx.note}',
              padding: EdgeInsets.zero,
              onPressed: isGoalLinked ? showLockedToast : deleteRow,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: colors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
