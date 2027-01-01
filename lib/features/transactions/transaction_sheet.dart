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
import '../../widgets/app_toast.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/segmented_control.dart';
import '../goals/goal_detail_screen.dart';
import 'post_save_effects.dart';

Future<bool?> showTransactionSheet(
  BuildContext context, {
  TransactionRecord? existing,
  TransactionType initialType = TransactionType.expense,
  int? initialAmount,
  String? initialCategoryId,
  String? initialNote,
  String? defaultDate,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (ctx) => TransactionSheet(
      existing: existing,
      initialType: initialType,
      initialAmount: initialAmount,
      initialCategoryId: initialCategoryId,
      initialNote: initialNote,
      defaultDate: defaultDate,
    ),
  );
}

class TransactionSheet extends ConsumerStatefulWidget {
  const TransactionSheet({
    super.key,
    this.existing,
    this.initialType = TransactionType.expense,
    this.initialAmount,
    this.initialCategoryId,
    this.initialNote,
    this.defaultDate,
  });

  final TransactionRecord? existing;
  final TransactionType initialType;
  final int? initialAmount;
  final String? initialCategoryId;
  final String? initialNote;
  final String? defaultDate;

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  late TransactionType _type;
  late TextEditingController _amountController;
  late TextEditingController _noteController;
  late String _selectedDate;
  String? _selectedCategoryId;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing != null && existing.type != TransactionType.adjustment
        ? existing.type
        : widget.initialType;
    _amountController = TextEditingController(
      text: existing != null
          ? existing.amount.abs().toString()
          : (widget.initialAmount?.toString() ?? ''),
    );
    _noteController = TextEditingController(
      text: existing?.note ?? widget.initialNote ?? '',
    );
    _selectedDate =
        existing?.date ?? widget.defaultDate ?? ref.read(todayProvider);
    _selectedCategoryId = existing?.categoryId ?? widget.initialCategoryId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _ensureCategoryForType(List<CategoryRecord> selectable) {
    if (_selectedCategoryId != null &&
        selectable.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId!;
    }
    final preferredId = _type == TransactionType.income
        ? 'cat-kiriman-ortu'
        : 'cat-makan';
    if (selectable.any((c) => c.id == preferredId)) {
      return preferredId;
    }
    return selectable.isNotEmpty ? selectable.first.id : '';
  }

  Future<void> _pickDate(String openingDate, String currentToday) async {
    final initial = dateFromString(_selectedDate);
    final minDate = dateFromString(openingDate);
    final maxDate = dateFromString(currentToday);
    final safeInitial = initial.isBefore(minDate)
        ? minDate
        : (initial.isAfter(maxDate) ? maxDate : initial);
    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: minDate.isAfter(maxDate) ? maxDate : minDate,
      lastDate: maxDate,
      helpText: 'Pilih tanggal transaksi',
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = toDateString(picked));
    }
  }

  Future<void> _save(List<CategoryRecord> selectable) async {
    final existing = widget.existing;
    final currentGoalIds = safeLoadedGoalIds(ref.read(goalIdsProvider));
    if (existing != null && isLinkedGoalTransaction(existing, currentGoalIds)) {
      setState(() => _errorText = UiStrings.savingsLockedMessage);
      return;
    }

    final parsedAmount = parseNominalInput(_amountController.text);
    if (parsedAmount == null || !isValidAmount(parsedAmount)) {
      setState(
        () => _errorText = 'Masukkan nominal antara Rp 1 dan Rp 1 miliar.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final isAdj = existing?.type == TransactionType.adjustment;
    final categoryId = isAdj ? null : _ensureCategoryForType(selectable);
    final selectedCatName = categoryId == null
        ? null
        : selectable.where((c) => c.id == categoryId).firstOrNull?.name;
    final rawNote = _noteController.text.trim();
    final note = rawNote.isNotEmpty
        ? rawNote
        : (isAdj
              ? 'Koreksi saldo'
              : (selectedCatName ??
                    (_type == TransactionType.income
                        ? 'Pemasukan'
                        : 'Pengeluaran')));

    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
    final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);

    try {
      if (existing != null) {
        final signedAmount = isAdj && existing.amount < 0
            ? -parsedAmount
            : parsedAmount;
        await repo.updateTransaction(
          existing.copyWith(
            type: isAdj ? TransactionType.adjustment : _type,
            amount: signedAmount,
            categoryId: categoryId,
            clearCategoryId: isAdj,
            clearGoalId: existing.goalId != null,
            note: note,
            date: _selectedDate,
          ),
        );
        // Decision 2 (Opsi A): editing to expense clears any no_spend mark on that date.
        if (!isAdj && _type == TransactionType.expense) {
          await repo.removeDayMark(_selectedDate);
        }
        HapticFeedback.lightImpact();
        if (mounted) {
          Navigator.of(context).pop(true);
          toastNotifier.show(message: 'Diperbarui · $note');
          return;
        }
      } else {
        final currentToday = ref.read(todayProvider);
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

        final created = await repo.addTransaction(
          type: _type,
          amount: parsedAmount,
          categoryId: categoryId,
          note: note,
          date: _selectedDate,
          source: TransactionSource.form,
        );
        if (mounted) {
          Navigator.of(context).pop(true);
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
          undoTx: () => repo.deleteTransaction(created.id),
          budgets: budgetSnapshot.budgets,
          budgetExpensesBefore: budgetSnapshot.expensesBefore,
          categoryNames: categoryNames,
          existingGoalIds: budgetSnapshot.existingGoalIds,
        );
        return;
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = 'Gagal menyimpan transaksi. Coba lagi.';
        });
      }
    }
  }

  Future<void> _delete(TransactionRecord existing) async {
    final currentGoalIds = safeLoadedGoalIds(ref.read(goalIdsProvider));
    if (isLinkedGoalTransaction(existing, currentGoalIds)) {
      setState(() => _errorText = UiStrings.savingsLockedMessage);
      return;
    }
    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    await repo.deleteTransaction(existing.id);
    if (mounted) {
      Navigator.of(context).pop(true);
      toastNotifier.show(
        message: 'Dihapus · ${existing.note}',
        onUndo: () => repo.restoreTransaction(existing),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final colors = context.appColors;
    final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));
    final isLockedGoal =
        existing != null && isLinkedGoalTransaction(existing, loadedGoalIds);

    if (isLockedGoal) {
      final goalId = existing.goalId;
      final canOpenGoal =
          goalId != null &&
          loadedGoalIds != null &&
          loadedGoalIds.contains(goalId);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHeader(
              title: 'Transaksi Tabungan',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 12),
            Text(
              UiStrings.savingsLockedMessage,
              style: TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            if (canOpenGoal)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Mengerti'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.push(
                          MaterialPageRoute<void>(
                            builder: (_) => GoalDetailScreen(goalId: goalId),
                          ),
                        );
                      },
                      child: const Text('Buka'),
                    ),
                  ),
                ],
              )
            else
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Mengerti'),
              ),
          ],
        ),
      );
    }

    final isAdj = existing?.type == TransactionType.adjustment;
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final selectable = ref.watch(selectableCategoriesProvider(kind));
    final currentToday = ref.watch(todayProvider);
    final openingDate =
        ref.watch(settingsProvider.select((s) => s.value?.openingDate)) ??
        currentToday;
    final activeCategoryId = _ensureCategoryForType(selectable);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHeader(
              title: existing == null ? 'Tambah Transaksi' : 'Ubah Transaksi',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 14),
            if (!isAdj) ...[
              AppSegmentedControl<TransactionType>(
                variant: AppSegmentedVariant.surfacePill,
                selectedTextColorFor: (v) =>
                    v == TransactionType.income ? colors.primary : colors.ink,
                segments: const [
                  (value: TransactionType.expense, label: 'Pengeluaran'),
                  (value: TransactionType.income, label: 'Pemasukan'),
                ],
                selected: _type,
                onChanged: (next) {
                  setState(() {
                    _type = next;
                    _selectedCategoryId = null;
                  });
                },
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Nominal',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                hintText: 'Contoh: 18000 atau 18rb',
                fillColor: colors.bg,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amountController,
              builder: (context, value, _) {
                final previewAmount = parseNominalInput(value.text);
                if (previewAmount == null || !isValidAmount(previewAmount)) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    formatFull(previewAmount),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                );
              },
            ),
            if (!isAdj) ...[
              const SizedBox(height: 16),
              Text(
                'Kategori',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final tileWidth = (constraints.maxWidth - gap * 2) / 3;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final cat in selectable)
                        SizedBox(
                          width: tileWidth,
                          child: _CategoryGridTile(
                            category: cat,
                            selected: cat.id == activeCategoryId,
                            onTap: () =>
                                setState(() => _selectedCategoryId = cat.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Catatan (opsional, maks 80)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Contoh: Kopi susu kampus',
                counterText: '',
                fillColor: colors.bg,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tanggal',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Material(
              color: colors.bg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colors.borderControl),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _pickDate(openingDate, currentToday),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatHistoryDayHeader(_selectedDate, currentToday)} (${formatShortDate(_selectedDate)})',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.warmInk,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Wrap(
              alignment: existing != null
                  ? WrapAlignment.spaceBetween
                  : WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (existing != null)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.warmInk,
                      side: BorderSide(color: colors.warmInk),
                      minimumSize: const Size(44, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _saving ? null : () => _delete(existing),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Hapus'),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: _saving ? null : () => _save(selectable),
                      child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton.outlined(
            tooltip: 'Tutup panel',
            style: IconButton.styleFrom(
              side: BorderSide(color: colors.border),
              padding: EdgeInsets.zero,
            ),
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, size: 20, color: colors.ink),
          ),
        ),
      ],
    );
  }
}

class _CategoryGridTile extends StatelessWidget {
  const _CategoryGridTile({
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
          side: BorderSide(
            color: selected ? colors.primary : colors.border,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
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
