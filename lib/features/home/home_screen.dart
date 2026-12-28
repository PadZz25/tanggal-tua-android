import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/parser/keywords.dart';
import '../../domain/parser/parse_quick_add.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../transactions/transaction_sheet.dart';
import 'hero_card.dart';
import 'quick_add_bar.dart';
import 'quick_chips.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _quickController = TextEditingController();
  final _quickFocus = FocusNode();
  String? _quickHint;

  @override
  void dispose() {
    _quickController.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd() async {
    final settings = ref.read(settingsProvider).value;
    final categories = ref.read(categoriesProvider).value ?? const [];
    final currentToday = ref.read(todayProvider);
    if (settings == null) return;

    final result = parseQuickAdd(
      _quickController.text,
      today: currentToday,
      categories: categories,
      openingDate: settings.openingDate,
    );

    switch (result) {
      case ParseFailure(:final hint):
        setState(() => _quickHint = hint);
      case ParseSuccess():
        final messenger = ScaffoldMessenger.of(context);
        final repo = ref.read(repositoryProvider);
        final created = await repo.addTransaction(
          type: result.type,
          amount: result.amount,
          categoryId: result.categoryId,
          note: result.note,
          date: result.date,
          source: TransactionSource.quick,
        );
        HapticFeedback.lightImpact();
        if (!mounted) return;
        _quickController.clear();
        setState(() => _quickHint = null);
        showUndoSnackBar(
          messenger: messenger,
          message: 'Tercatat: ${created.note} ${formatHeroShort(created.amount)}',
          onUndo: () => repo.deleteTransaction(created.id),
        );
    }
  }

  Future<void> _tapTemplate(TemplateRecord tpl) async {
    final currentToday = ref.read(todayProvider);
    final messenger = ScaffoldMessenger.of(context);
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
    if (!mounted) return;
    showUndoSnackBar(
      messenger: messenger,
      message: 'Tercatat: ${created.note} ${formatHeroShort(created.amount)}',
      onUndo: () => repo.deleteTransaction(created.id),
    );
  }

  Future<void> _openAddTemplateSheet() async {
    final categories = ref.read(categoriesProvider).value ?? const [];
    final expenseCats = getSelectableCategories(categories, CategoryKind.expense);
    final labelCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var selectedCatId = expenseCats.isNotEmpty ? expenseCats.first.id : 'cat-jajan';
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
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
                    children: expenseCats.map((cat) {
                      final active = cat.id == selectedCatId;
                      return ChoiceChip(
                        selected: active,
                        showCheckmark: false,
                        label: Text(cat.name),
                        onSelected: (_) =>
                            setModalState(() => selectedCatId = cat.id),
                      );
                    }).toList(),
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
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final settings = ref.watch(settingsProvider).value;
    final homeState = ref.watch(homeStateProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final templates = ref.watch(templatesProvider).value ?? const [];
    final transactions = ref.watch(transactionsProvider).value ?? const [];
    final currentToday = ref.watch(todayProvider);
    final showPaydayBanner = ref.watch(paydayRolledBannerProvider);

    if (settings == null || homeState == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final catMap = {for (final c in categories) c.id: c};
    final todayTxs = transactions
        .where((tx) => tx.date == currentToday)
        .take(3)
        .toList();

    return Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                Row(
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
                ),
                const SizedBox(height: 12),
                if (showPaydayBanner) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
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
                              ref
                                  .read(paydayRolledBannerProvider.notifier)
                                  .dismiss();
                              showTransactionSheet(
                                context,
                                initialType: TransactionType.income,
                              );
                            },
                            child: const Text('Catat'),
                          ),
                          IconButton(
                            onPressed: () => ref
                                .read(paydayRolledBannerProvider.notifier)
                                .dismiss(),
                            tooltip: 'Tutup',
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                HeroCard(
                  state: homeState,
                  nextPayday: settings.nextPayday,
                  today: currentToday,
                  onRecordIncome: () => showTransactionSheet(
                    context,
                    initialType: TransactionType.income,
                  ),
                  onEditPayday: () =>
                      ref.read(activeTabProvider.notifier).setTab(2),
                ),
                const SizedBox(height: 16),
                QuickChips(
                  templates: templates,
                  onTapTemplate: _tapTemplate,
                  onAddTemplate: _openAddTemplateSheet,
                ),
                const SizedBox(height: 16),
                Card(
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
                              onPressed: () => ref
                                  .read(activeTabProvider.notifier)
                                  .setTab(1),
                              child: const Text(UiStrings.seeAllLink),
                            ),
                          ],
                        ),
                        if (todayTxs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(0, 6, 4, 8),
                            child: Text(
                              UiStrings.emptyToday,
                              style: TextStyle(
                                fontSize: 14,
                                color: colors.muted,
                              ),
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
                                  : () => showTransactionSheet(
                                      context,
                                      existing: tx,
                                    ),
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: isIncome
                                            ? colors.primary
                                            : colors.ink,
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
                ),
              ],
            ),
          ),
        ),
        QuickAddBar(
          controller: _quickController,
          focusNode: _quickFocus,
          hintMessage: _quickHint,
          onSubmit: _submitQuickAdd,
          onChanged: (_) {
            if (_quickHint != null) setState(() => _quickHint = null);
          },
        ),
      ],
    );
  }
}
