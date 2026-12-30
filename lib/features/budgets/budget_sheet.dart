import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/budgets.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/segmented_control.dart';

Future<void> showBudgetSheet(
  BuildContext context, {
  BudgetRecord? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (_) => BudgetSheet(existing: existing),
  );
}

class BudgetSheet extends ConsumerStatefulWidget {
  const BudgetSheet({super.key, this.existing});

  final BudgetRecord? existing;

  @override
  ConsumerState<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<BudgetSheet> {
  late BudgetPeriod _period;
  late TextEditingController _amountController;
  String? _selectedCategoryId;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _period = existing?.period ?? BudgetPeriod.month;
    _selectedCategoryId = existing?.categoryId;
    _amountController = TextEditingController(
      text: existing != null ? existing.amount.toString() : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _resolveCategoryId(List<CategoryRecord> available) {
    final existing = widget.existing;
    if (existing != null) return existing.categoryId;
    if (_selectedCategoryId != null &&
        available.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId!;
    }
    return available.isNotEmpty ? available.first.id : '';
  }

  Future<void> _save(List<CategoryRecord> available) async {
    final categoryId = _resolveCategoryId(available);
    if (categoryId.isEmpty) {
      setState(() => _errorText = 'Pilih kategori terlebih dahulu.');
      return;
    }

    final parsedAmount = parseNominalInput(_amountController.text);
    if (parsedAmount == null ||
        parsedAmount < minBudgetAmount ||
        parsedAmount > maxBudgetAmount) {
      setState(
        () => _errorText =
            'Nominal anggaran antara Rp 1.000 sampai Rp 1.000.000.000.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final catName = ref.read(categoryMapProvider)[categoryId]?.name ?? 'Kategori';
    final isEdit = widget.existing != null;

    try {
      await repo.upsertBudget(
        categoryId: categoryId,
        period: _period,
        amount: parsedAmount,
      );
      HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop();
        toastNotifier.show(
          message: isEdit
              ? 'Anggaran $catName diperbarui'
              : 'Anggaran $catName disimpan',
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = err is ArgumentError
              ? (err.message?.toString() ?? 'Gagal menyimpan anggaran.')
              : 'Gagal menyimpan anggaran.';
        });
      }
    }
  }

  Future<void> _delete(BudgetRecord existing) async {
    setState(() => _saving = true);
    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final catName =
        ref.read(categoryMapProvider)[existing.categoryId]?.name ?? 'Kategori';
    final deleted = await repo.deleteBudget(existing.categoryId);
    HapticFeedback.lightImpact();
    if (mounted) {
      Navigator.of(context).pop();
      toastNotifier.show(
        message: 'Anggaran $catName dihapus (riwayat transaksi tetap aman)',
        onUndo: () => repo.restoreBudget(deleted ?? existing),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final existing = widget.existing;
    final catMap = ref.watch(categoryMapProvider);
    final expenseCats = ref.watch(
      selectableCategoriesProvider(CategoryKind.expense),
    );
    final existingBudgets = ref.watch(budgetsProvider).value ?? const [];
    final budgetedIds = existingBudgets.map((b) => b.categoryId).toSet();
    final availableCategories = expenseCats
        .where((c) => !budgetedIds.contains(c.id))
        .toList();
    final activeCategoryId = _resolveCategoryId(availableCategories);
    final editCatName = existing != null
        ? (catMap[existing.categoryId]?.name ?? '')
        : '';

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    existing != null
                        ? 'Ubah Anggaran $editCatName'.trim()
                        : 'Atur Anggaran Kategori',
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
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: colors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (existing == null) ...[
              Text(
                'Kategori',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              // Decision 2 (Opsi A): 3-column colored grid matching TransactionSheet.
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 8.0;
                  final tileWidth = (constraints.maxWidth - gap * 2) / 3;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final cat in availableCategories)
                        SizedBox(
                          width: tileWidth,
                          child: _BudgetCategoryTile(
                            category: cat,
                            selected: cat.id == activeCategoryId,
                            onTap: () => setState(() {
                              _selectedCategoryId = cat.id;
                              if (_errorText != null) _errorText = null;
                            }),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Periode anggaran',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 8),
            AppSegmentedControl<BudgetPeriod>(
              variant: AppSegmentedVariant.primary,
              segments: const [
                (value: BudgetPeriod.week, label: 'Minggu'),
                (value: BudgetPeriod.month, label: 'Bulan'),
              ],
              selected: _period,
              onChanged: (next) => setState(() => _period = next),
            ),
            const SizedBox(height: 16),
            Text(
              'Batas nominal',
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
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(availableCategories),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                hintText: 'Contoh: 300rb',
                fillColor: colors.bg,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amountController,
              builder: (context, value, _) {
                final parsed = parseNominalInput(value.text);
                if (parsed == null ||
                    parsed < minBudgetAmount ||
                    parsed > maxBudgetAmount) {
                  return const SizedBox.shrink();
                }
                final unit = _period == BudgetPeriod.week ? 'minggu' : 'bulan';
                return Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    '${formatFull(parsed)} per $unit',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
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
                      padding: const EdgeInsets.symmetric(horizontal: 14),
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
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: _saving
                          ? null
                          : () => _save(availableCategories),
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

class _BudgetCategoryTile extends StatelessWidget {
  const _BudgetCategoryTile({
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
      container: true,
      button: true,
      selected: selected,
      label: category.name,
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
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Row(
                  children: [
                    CategoryIconBadge(
                      category: category,
                      size: 28,
                      iconSize: 15,
                    ),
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
      ),
    );
  }
}
