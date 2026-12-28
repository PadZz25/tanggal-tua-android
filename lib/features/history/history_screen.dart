import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../transactions/transaction_sheet.dart';

enum _HistoryFilter { all, expense, income }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final transactionsAsync = ref.watch(transactionsProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final currentToday = ref.watch(todayProvider);
    final catMap = {for (final c in categories) c.id: c};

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
            child: SegmentedButton<_HistoryFilter>(
              segments: const [
                ButtonSegment(value: _HistoryFilter.all, label: Text('Semua')),
                ButtonSegment(
                  value: _HistoryFilter.expense,
                  label: Text('Keluar'),
                ),
                ButtonSegment(
                  value: _HistoryFilter.income,
                  label: Text('Masuk'),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (sel) => setState(() => _filter = sel.first),
            ),
          ),
          Expanded(
            child: transactionsAsync.when(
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
              data: (allTxs) {
                final filtered = allTxs.where((tx) {
                  return switch (_filter) {
                    _HistoryFilter.all => true,
                    _HistoryFilter.expense => tx.type == TransactionType.expense,
                    _HistoryFilter.income => tx.type == TransactionType.income,
                  };
                }).toList();

                if (filtered.isEmpty) {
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

                final grouped = <String, List<TransactionRecord>>{};
                for (final tx in filtered) {
                  grouped.putIfAbsent(tx.date, () => []).add(tx);
                }
                final dates = grouped.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: dates.length,
                  itemBuilder: (ctx, index) {
                    final date = dates[index];
                    final items = grouped[date]!;
                    // Match allowance rules: exclude adjustment and savings transfers (goalId != null).
                    final dailyExpense = items
                        .where(
                          (tx) =>
                              tx.type == TransactionType.expense &&
                              tx.goalId == null,
                        )
                        .fold<int>(0, (sum, tx) => sum + tx.amount);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    formatHistoryDayHeader(date, currentToday),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: colors.muted,
                                    ),
                                  ),
                                ),
                                if (dailyExpense > 0)
                                  Text(
                                    'Keluar ${formatHeroShort(dailyExpense)}',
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
                          Card(
                            child: Column(
                              children: [
                                for (var i = 0; i < items.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 64,
                                      color: colors.borderSoft,
                                    ),
                                  _HistoryRow(
                                    tx: items[i],
                                    category: items[i].categoryId != null
                                        ? catMap[items[i].categoryId]
                                        : null,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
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

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({required this.tx, required this.category});

  final TransactionRecord tx;
  final CategoryRecord? category;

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
      borderRadius: BorderRadius.circular(18),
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
          borderRadius: BorderRadius.circular(18),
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
