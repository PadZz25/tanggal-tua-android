import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../../widgets/segmented_control.dart';
import '../transactions/transaction_sheet.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final filter = ref.watch(historyFilterProvider);
    final itemsAsync = ref.watch(historyListItemsProvider);
    final currentToday = ref.watch(todayProvider);
    final catMap = ref.watch(categoryMapProvider);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Riwayat',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                ),
                IconButton.outlined(
                  onPressed: () => showTransactionSheet(context),
                  tooltip: 'Tambah transaksi',
                  style: IconButton.styleFrom(
                    side: BorderSide(color: colors.border),
                    backgroundColor: colors.surface,
                  ),
                  icon: Icon(Icons.add_rounded, color: colors.ink),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: AppSegmentedControl<HistoryFilter>(
              segments: const [
                (value: HistoryFilter.all, label: 'Semua'),
                (value: HistoryFilter.expense, label: 'Keluar'),
                (value: HistoryFilter.income, label: 'Masuk'),
              ],
              selected: filter,
              onChanged: (next) =>
                  ref.read(historyFilterProvider.notifier).setFilter(next),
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
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const RecehMascot(mood: MascotMood.smile, size: 56),
                          const SizedBox(height: 14),
                          Text(
                            UiStrings.emptyHistory,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  key: const PageStorageKey<String>('history_list'),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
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
                                'Keluar ${formatHeroShort(item.dailyExpense)}',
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
  const _GroupedHistoryRow({required this.item, required this.category});

  final HistoryTxItem item;
  final CategoryRecord? category;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.vertical(
      top: item.isFirst ? const Radius.circular(18) : Radius.zero,
      bottom: item.isLast ? const Radius.circular(18) : Radius.zero,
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
  });

  final TransactionRecord tx;
  final CategoryRecord? category;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final isIncome = tx.type == TransactionType.income;
    final isAdjustment = tx.type == TransactionType.adjustment;
    final isSavings = tx.goalId != null;

    final amountLabel = isAdjustment
        ? formatFull(tx.amount)
        : (isIncome
              ? '+${formatFull(tx.amount)}'
              : '$minusSign${formatFull(tx.amount)}');

    final tile = InkWell(
      borderRadius: borderRadius,
      onTap: isAdjustment
          ? null
          : () => showTransactionSheet(context, existing: tx),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CategoryIconBadge(category: category, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tx.note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      if (isSavings) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryTint,
                            borderRadius: BorderRadius.circular(6),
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
                  const SizedBox(height: 2),
                  Text(
                    isAdjustment
                        ? 'Koreksi saldo'
                        : (category?.name ?? 'Lainnya'),
                    style: TextStyle(fontSize: 12, color: colors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountLabel,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isIncome ? colors.primary : colors.ink,
              ),
            ),
          ],
        ),
      ),
    );

    if (isAdjustment || isSavings) return tile;

    return Dismissible(
      key: ValueKey('tx-${tx.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: colors.warm,
          borderRadius: borderRadius,
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) async {
        final repo = ref.read(repositoryProvider);
        final messenger = ScaffoldMessenger.of(context);
        await repo.deleteTransaction(tx.id);
        showUndoSnackBar(
          messenger: messenger,
          message: 'Transaksi dihapus',
          onUndo: () => repo.restoreTransaction(tx),
        );
      },
      child: tile,
    );
  }
}
