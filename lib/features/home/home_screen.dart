import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../transactions/transaction_sheet.dart';
import 'hero_card.dart';
import 'quick_add_bar.dart';
import 'quick_chips.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(
      settingsProvider.select((s) => s.value != null),
    ) && ref.watch(homeStateProvider.select((h) => h != null));

    if (!ready) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: ListView(
              key: const PageStorageKey<String>('home_list'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: const [
                _HomeHeader(),
                SizedBox(height: 12),
                _PaydayBannerSection(),
                _HeroSection(),
                SizedBox(height: 16),
                _QuickChipsSection(),
                SizedBox(height: 16),
                _TodayTransactionsSection(),
              ],
            ),
          ),
        ),
        const QuickAddBar(),
      ],
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        const RecehMascot(size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            UiStrings.appName,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
        ),
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton.outlined(
            onPressed: () => showTransactionSheet(context),
            tooltip: 'Tambah transaksi',
            style: IconButton.styleFrom(
              side: BorderSide(color: colors.border),
              backgroundColor: colors.surface,
            ),
            icon: Icon(Icons.add_rounded, color: colors.ink),
          ),
        ),
      ],
    );
  }
}

class _PaydayBannerSection extends ConsumerWidget {
  const _PaydayBannerSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showBanner = ref.watch(paydayRolledBannerProvider);
    if (!showBanner) return const SizedBox.shrink();
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.account_balance_wallet_rounded,
                size: 20,
                color: colors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  UiStrings.paydayPrompt,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  ref.read(paydayRolledBannerProvider.notifier).dismiss();
                  showTransactionSheet(
                    context,
                    initialType: TransactionType.income,
                  );
                },
                child: const Text('Catat'),
              ),
              IconButton(
                onPressed: () =>
                    ref.read(paydayRolledBannerProvider.notifier).dismiss(),
                tooltip: 'Tutup',
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroSection extends ConsumerWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeState = ref.watch(homeStateProvider);
    final nextPayday = ref.watch(
      settingsProvider.select((s) => s.value?.nextPayday),
    );
    final currentToday = ref.watch(todayProvider);
    if (homeState == null || nextPayday == null) return const SizedBox.shrink();

    return HeroCard(
      state: homeState,
      nextPayday: nextPayday,
      today: currentToday,
      onRecordIncome: () => showTransactionSheet(
        context,
        initialType: TransactionType.income,
      ),
      onEditPayday: () => ref.read(activeTabProvider.notifier).setTab(2),
    );
  }
}

class _QuickChipsSection extends ConsumerWidget {
  const _QuickChipsSection();

  Future<void> _tapTemplate(
    BuildContext context,
    WidgetRef ref,
    TemplateRecord tpl,
  ) async {
    final currentToday = ref.read(todayProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
    final repo = ref.read(repositoryProvider);
    final created = await repo.addTransaction(
      type: TransactionType.expense,
      amount: tpl.amount,
      categoryId: tpl.categoryId,
      note: tpl.label,
      date: currentToday,
      source: TransactionSource.template,
    );
    await repo.incrementTemplateUsage(tpl.id);
    HapticFeedback.lightImpact();
    mascotReaction.trigger();
    toastNotifier.show(
      message: formatSavedToastMessage(created),
      onUndo: () => repo.deleteTransaction(created.id),
    );
  }

  Future<void> _openAddTemplateSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final expenseCats = ref.read(
      selectableCategoriesProvider(CategoryKind.expense),
    );
    final labelCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var selectedCatId = expenseCats.isNotEmpty
        ? expenseCats.first.id
        : 'cat-jajan';
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetAnimationStyleFor(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final colors = ctx.appColors;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 4,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tambah template catat cepat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: labelCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Nama',
                      hintText: 'Contoh: Es teh',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nominal',
                      hintText: 'Contoh: 5rb',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: expenseCats
                        .map(
                          (cat) => CategoryChip(
                            label: cat.name,
                            selected: cat.id == selectedCatId,
                            onTap: () =>
                                setModalState(() => selectedCatId = cat.id),
                          ),
                        )
                        .toList(),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.warmInk,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      final label = labelCtrl.text.trim();
                      final amount = parseNominalInput(amountCtrl.text);
                      if (label.isEmpty ||
                          amount == null ||
                          !isValidAmount(amount)) {
                        setModalState(
                          () => error = 'Isi nama dan nominal yang valid.',
                        );
                        return;
                      }
                      await ref.read(repositoryProvider).addTemplate(
                            label: label,
                            amount: amount,
                            categoryId: selectedCatId,
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Simpan template'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topTemplates = ref.watch(topTemplatesProvider);
    return QuickChips(
      topTemplates: topTemplates,
      onTapTemplate: (tpl) => _tapTemplate(context, ref, tpl),
      onAddTemplate: () => _openAddTemplateSheet(context, ref),
    );
  }
}

class _TodayTransactionsSection extends ConsumerWidget {
  const _TodayTransactionsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final todayTxs = ref.watch(todayTopTransactionsProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    UiStrings.todaySectionTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(activeTabProvider.notifier).setTab(1),
                  child: const Text(UiStrings.seeAllLink),
                ),
              ],
            ),
            if (todayTxs.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 4, 8),
                child: Text(
                  UiStrings.emptyToday,
                  style: TextStyle(fontSize: 14, color: colors.muted),
                ),
              )
            else
              ...todayTxs.map((tx) {
                final cat = tx.categoryId != null
                    ? catMap[tx.categoryId]
                    : null;
                final isIncome = tx.type == TransactionType.income;
                final isAdj = tx.type == TransactionType.adjustment;
                final amountLabel = isAdj
                    ? formatFull(tx.amount)
                    : (isIncome
                          ? '+${formatFull(tx.amount)}'
                          : '$minusSign${formatFull(tx.amount)}');
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: isAdj
                      ? null
                      : () => showTransactionSheet(context, existing: tx),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 2,
                    ),
                    child: Row(
                      children: [
                        CategoryIconBadge(category: cat, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tx.note,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                ),
                              ),
                              Text(
                                isAdj
                                    ? 'Koreksi saldo'
                                    : (cat?.name ?? 'Lainnya'),
                                style: TextStyle(
                                  fontSize: 12,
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
              }),
          ],
        ),
      ),
    );
  }
}
