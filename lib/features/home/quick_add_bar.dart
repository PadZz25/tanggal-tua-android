import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/parser/parse_quick_add.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/category_icon.dart';
import '../transactions/post_save_effects.dart';
import '../transactions/transaction_sheet.dart';
import 'quick_chips.dart';

class QuickAddBar extends ConsumerStatefulWidget {
  const QuickAddBar({super.key});

  @override
  ConsumerState<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends ConsumerState<QuickAddBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _hintMessage;
  TransactionType? _manualTypeOverride;
  String? _manualCategoryIdOverride;
  String _lastPhraseKey = '';

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetDraftOverrides() {
    _manualTypeOverride = null;
    _manualCategoryIdOverride = null;
    _lastPhraseKey = '';
  }

  TransactionType _effectiveType(ParseSuccess parsed) {
    return _manualTypeOverride ?? parsed.type;
  }

  String _effectiveCategoryId(
    ParseSuccess parsed,
    TransactionType effectiveType,
    List<CategoryRecord> categories,
  ) {
    final targetKind = effectiveType == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    if (_manualCategoryIdOverride != null &&
        categories.any(
          (c) =>
              c.id == _manualCategoryIdOverride &&
              c.kind == targetKind &&
              !c.isSystem,
        )) {
      return _manualCategoryIdOverride!;
    }
    if (effectiveType != parsed.type) {
      return matchCategoryForType(
        parsed.hasUserNote ? parsed.note : '',
        effectiveType,
        categories,
      );
    }
    return parsed.categoryId;
  }

  void _handleTextChanged(
    String text, {
    required String? openingDate,
    required List<CategoryRecord> categories,
    required List<KeywordOverrideRecord> overrides,
    required String currentToday,
  }) {
    var needsRebuild = false;
    if (_hintMessage != null) {
      _hintMessage = null;
      needsRebuild = true;
    }

    if (text.trim().isEmpty) {
      if (_manualTypeOverride != null ||
          _manualCategoryIdOverride != null ||
          _lastPhraseKey.isNotEmpty) {
        _resetDraftOverrides();
        needsRebuild = true;
      }
    } else if (openingDate != null) {
      final parsed = parseQuickAdd(
        text,
        today: currentToday,
        categories: categories,
        openingDate: openingDate,
        overrides: overrides,
      );
      if (parsed is ParseSuccess && parsed.phraseCandidate != _lastPhraseKey) {
        _lastPhraseKey = parsed.phraseCandidate;
        _manualTypeOverride = null;
        _manualCategoryIdOverride = null;
        needsRebuild = true;
      }
    }

    if (needsRebuild) {
      setState(() {});
    }
  }

  Future<void> _openCategoryPicker({
    required TransactionType type,
    required String selectedCategoryId,
  }) async {
    final kind = type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final selectable = ref.read(selectableCategoriesProvider(kind));
    if (selectable.isEmpty) return;

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetAnimationStyleFor(context),
      builder: (ctx) {
        final colors = ctx.appColors;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                type == TransactionType.income
                    ? 'Pilih kategori masuk'
                    : 'Pilih kategori keluar',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (ctx, constraints) {
                  const gap = 8.0;
                  final tileWidth = (constraints.maxWidth - gap * 2) / 3;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final cat in selectable)
                        SizedBox(
                          width: tileWidth,
                          child: _PickerCategoryTile(
                            category: cat,
                            selected: cat.id == selectedCategoryId,
                            onTap: () => Navigator.of(ctx).pop(cat.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _manualCategoryIdOverride = picked);
    }
  }

  Future<void> _openManualForm() async {
    _focusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    final openingDate = ref.read(settingsProvider).value?.openingDate;
    final categories = ref.read(categoriesProvider).value ?? const [];
    final overrides = ref.read(keywordOverridesProvider).value ?? const [];
    final currentToday = ref.read(todayProvider);

    final draft = extractQuickAddDraft(
      _controller.text,
      today: currentToday,
      categories: categories,
      overrides: overrides,
      openingDate: openingDate,
      manualType: _manualTypeOverride,
      manualCategoryId: _manualCategoryIdOverride,
    );

    final saved = await showTransactionSheet(
      context,
      initialType: draft.type,
      initialAmount: draft.amount,
      initialCategoryId: draft.categoryId,
      initialNote: draft.note,
      defaultDate: draft.date,
    );
    if (!mounted) return;
    _focusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    if (saved == true) {
      _controller.clear();
      setState(() {
        _hintMessage = null;
        _resetDraftOverrides();
      });
    }
  }

  Future<void> _submitQuickAdd() async {
    final openingDate = ref.read(settingsProvider).value?.openingDate;
    final categories = ref.read(categoriesProvider).value ?? const [];
    final overrides = ref.read(keywordOverridesProvider).value ?? const [];
    final currentToday = ref.read(todayProvider);
    if (openingDate == null) return;

    final result = parseQuickAdd(
      _controller.text,
      today: currentToday,
      categories: categories,
      openingDate: openingDate,
      overrides: overrides,
    );

    switch (result) {
      case ParseFailure(:final hint):
        setState(() => _hintMessage = hint);
        _focusNode.requestFocus();
      case ParseSuccess():
        final effectiveType = _effectiveType(result);
        final effectiveCategoryId = _effectiveCategoryId(
          result,
          effectiveType,
          categories,
        );
        final didCorrect =
            effectiveType != result.type ||
            effectiveCategoryId != result.categoryId;
        final phraseToSave = result.phraseCandidate;

        final toastNotifier = ref.read(toastProvider.notifier);
        final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
        final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);
        final repo = ref.read(repositoryProvider);
        final lastCelebratedStreak =
            ref.read(settingsProvider).value?.lastCelebratedStreak ?? 0;
        final loggedTxDatesBefore =
            ref.read(loggedTransactionDatesProvider).value ??
            await repo.getLoggedTransactionDates();
        final dayMarksBefore =
            ref.read(dayMarksProvider).value ?? await repo.getAllDayMarks();
        final budgetSnapshot = await captureBudgetSnapshotBeforeSave(
          repo: repo,
          today: currentToday,
          cachedBudgets: ref.read(budgetsProvider).value,
          cachedGoalIds: safeLoadedGoalIds(ref.read(goalIdsProvider)),
        );
        final categoryNames = {
          for (final e in ref.read(categoryMapProvider).entries)
            e.key: e.value.name,
        };

        KeywordOverrideRecord? previousOverride;
        var wroteOverride = false;
        if (didCorrect && phraseToSave.isNotEmpty) {
          previousOverride = await repo.getKeywordOverride(phraseToSave);
          await repo.upsertKeywordOverride(
            phrase: phraseToSave,
            type: effectiveType,
            categoryId: effectiveCategoryId,
          );
          wroteOverride = true;
        }

        final note = result.hasUserNote
            ? result.note
            : (effectiveType == TransactionType.income
                  ? 'Pemasukan'
                  : 'Pengeluaran');

        final created = await repo.addTransaction(
          type: effectiveType,
          amount: result.amount,
          categoryId: effectiveCategoryId,
          note: note,
          date: result.date,
          source: TransactionSource.quick,
        );
        if (mounted) {
          _controller.clear();
          _focusNode.unfocus();
          setState(() {
            _hintMessage = null;
            _resetDraftOverrides();
          });
        }
        await runNewTransactionEffects(
          repo: repo,
          toastNotifier: toastNotifier,
          mascotReaction: mascotReaction,
          mascotCelebration: mascotCelebration,
          createdTx: created,
          loggedTxDatesBefore: loggedTxDatesBefore,
          dayMarksBefore: dayMarksBefore,
          lastCelebratedStreak: lastCelebratedStreak,
          today: currentToday,
          baseMessage: formatSavedToastMessage(created),
          undoTx: () async {
            await repo.deleteTransaction(created.id);
            if (wroteOverride) {
              if (previousOverride != null) {
                await repo.restoreKeywordOverride(previousOverride);
              } else {
                await repo.deleteKeywordOverride(phraseToSave);
              }
            }
          },
          budgets: budgetSnapshot.budgets,
          budgetExpensesBefore: budgetSnapshot.expensesBefore,
          categoryNames: categoryNames,
          existingGoalIds: budgetSnapshot.existingGoalIds,
        );
    }
  }

  Future<void> _tapTemplate(TemplateRecord tpl) async {
    final currentToday = ref.read(todayProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
    final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);
    final repo = ref.read(repositoryProvider);
    final lastCelebratedStreak =
        ref.read(settingsProvider).value?.lastCelebratedStreak ?? 0;
    final loggedTxDatesBefore =
        ref.read(loggedTransactionDatesProvider).value ??
        await repo.getLoggedTransactionDates();
    final dayMarksBefore =
        ref.read(dayMarksProvider).value ?? await repo.getAllDayMarks();
    final budgetSnapshot = await captureBudgetSnapshotBeforeSave(
      repo: repo,
      today: currentToday,
      cachedBudgets: ref.read(budgetsProvider).value,
      cachedGoalIds: safeLoadedGoalIds(ref.read(goalIdsProvider)),
    );
    final categoryNames = {
      for (final e in ref.read(categoryMapProvider).entries)
        e.key: e.value.name,
    };

    final result = await repo.applyTemplateQuickTap(
      templateId: tpl.id,
      date: currentToday,
    );
    await runNewTransactionEffects(
      repo: repo,
      toastNotifier: toastNotifier,
      mascotReaction: mascotReaction,
      mascotCelebration: mascotCelebration,
      createdTx: result.transaction,
      loggedTxDatesBefore: loggedTxDatesBefore,
      dayMarksBefore: dayMarksBefore,
      lastCelebratedStreak: lastCelebratedStreak,
      today: currentToday,
      baseMessage: 'Tersimpan · ${tpl.label} ${formatShort(-tpl.amount)}',
      undoTx: () => repo.revertTemplateQuickTap(
        templateId: tpl.id,
        transactionId: result.transaction.id,
        previousUsageCount: result.previousUsageCount,
      ),
      budgets: budgetSnapshot.budgets,
      budgetExpensesBefore: budgetSnapshot.expensesBefore,
      categoryNames: categoryNames,
      existingGoalIds: budgetSnapshot.existingGoalIds,
    );
  }

  Future<void> _openAddTemplateSheet() async {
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
  Widget build(BuildContext context) {
    ref.listen<int>(quickAddFocusTickProvider, (prev, next) {
      if (prev != next && mounted) {
        _focusNode.requestFocus();
      }
    });
    final colors = context.appColors;
    final openingDate = ref.watch(
      settingsProvider.select((s) => s.value?.openingDate),
    );
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);
    final overrides = ref.watch(keywordOverridesProvider).value ?? const [];
    final topTemplates = ref.watch(topTemplatesProvider);
    final currentToday = ref.watch(todayProvider);

    return Container(
      color: colors.bg,
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              ParseSuccess? parsedSuccess;
              if (_hintMessage == null &&
                  openingDate != null &&
                  value.text.trim().isNotEmpty) {
                final parsed = parseQuickAdd(
                  value.text,
                  today: currentToday,
                  categories: categories,
                  openingDate: openingDate,
                  overrides: overrides,
                );
                if (parsed is ParseSuccess) {
                  parsedSuccess = parsed;
                }
              }

              if (parsedSuccess != null) {
                final activeType = _effectiveType(parsedSuccess);
                final activeCatId = _effectiveCategoryId(
                  parsedSuccess,
                  activeType,
                  categories,
                );
                final isIncome = activeType == TransactionType.income;
                final catName = catMap[activeCatId]?.name ?? 'Lainnya';
                final amountText = isIncome
                    ? '+${formatHeroShort(parsedSuccess.amount)}'
                    : formatHeroShort(parsedSuccess.amount);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        _CorrectionChip(
                          key: const ValueKey('quick_add_type_chip'),
                          label: isIncome ? 'Masuk' : 'Keluar',
                          icon: Icons.swap_horiz_rounded,
                          bgColor: isIncome
                              ? colors.primaryTint
                              : colors.statusHabisBg,
                          fgColor: isIncome ? colors.primary : colors.warmInk,
                          semanticLabel: isIncome
                              ? 'Jenis Masuk. Ketuk untuk ubah ke Keluar'
                              : 'Jenis Keluar. Ketuk untuk ubah ke Masuk',
                          onTap: () => setState(() {
                            _manualTypeOverride = isIncome
                                ? TransactionType.expense
                                : TransactionType.income;
                            _manualCategoryIdOverride = null;
                          }),
                        ),
                        const SizedBox(width: 8),
                        _CorrectionChip(
                          key: const ValueKey('quick_add_category_chip'),
                          label: catName,
                          icon: Icons.expand_more_rounded,
                          bgColor: colors.surface,
                          fgColor: colors.ink,
                          borderColor: colors.borderControl,
                          semanticLabel:
                              'Kategori $catName. Ketuk untuk ganti kategori',
                          onTap: () => _openCategoryPicker(
                            type: activeType,
                            selectedCategoryId: activeCatId,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          amountText,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: QuickChips(
                  topTemplates: topTemplates,
                  onTapTemplate: _tapTemplate,
                  onAddTemplate: _openAddTemplateSheet,
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ListenableBuilder(
              listenable: _focusNode,
              builder: (context, child) {
                final focused = _focusNode.hasFocus;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: focused ? colors.primary : colors.borderControl,
                      width: focused ? 2 : 1,
                    ),
                  ),
                  child: child,
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: colors.bg,
                            foregroundColor: colors.ink,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 44),
                          ),
                          tooltip: 'Buka form lengkap',
                          onPressed: _openManualForm,
                          icon: const Icon(Icons.edit_note_rounded, size: 22),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Semantics(
                          label: UiStrings.quickInputLabel,
                          child: TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submitQuickAdd(),
                            onChanged: (text) => _handleTextChanged(
                              text,
                              openingDate: openingDate,
                              categories: categories,
                              overrides: overrides,
                              currentToday: currentToday,
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: colors.ink,
                            ),
                            decoration: InputDecoration(
                              hintText: UiStrings.quickInputPlaceholder,
                              hintStyle: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: colors.muted,
                              ),
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 44),
                          ),
                          tooltip: 'Simpan catatan cepat',
                          onPressed: _submitQuickAdd,
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_hintMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 6, 32, 0),
              child: Text(
                _hintMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.warmInk,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CorrectionChip extends StatelessWidget {
  const _CorrectionChip({
    super.key,
    required this.label,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.semanticLabel,
    required this.onTap,
    this.borderColor,
  });

  final String label;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final Color? borderColor;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: borderColor != null
              ? BorderSide(color: borderColor!)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(icon, size: 16, color: fgColor),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerCategoryTile extends StatelessWidget {
  const _PickerCategoryTile({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final CategoryRecord category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primaryTint : colors.bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? colors.primary : colors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                children: [
                  CategoryIconBadge(category: category, size: 28, iconSize: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      category.name,
                      maxLines: 2,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.15,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: colors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
