import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/parser/keywords.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';

void showUndoSnackBar({
  required ScaffoldMessengerState messenger,
  required String message,
  required VoidCallback onUndo,
}) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 3),
      // material_ui defaults persist to true when action != null, blocking auto-dismiss.
      persist: false,
      action: SnackBarAction(
        label: UiStrings.undoButton,
        onPressed: onUndo,
      ),
    ),
  );
}

Future<void> showTransactionSheet(
  BuildContext context, {
  TransactionRecord? existing,
  TransactionType initialType = TransactionType.expense,
  String? defaultDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => TransactionSheet(
      existing: existing,
      initialType: initialType,
      defaultDate: defaultDate,
    ),
  );
}

class TransactionSheet extends ConsumerStatefulWidget {
  const TransactionSheet({
    super.key,
    this.existing,
    this.initialType = TransactionType.expense,
    this.defaultDate,
  });

  final TransactionRecord? existing;
  final TransactionType initialType;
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
      text: existing != null ? existing.amount.toString() : '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _selectedDate = existing?.date ?? widget.defaultDate ?? ref.read(todayProvider);
    _selectedCategoryId = existing?.categoryId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _ensureCategoryForType(
    List<CategoryRecord> categories,
    TransactionType type,
  ) {
    final kind = type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final selectable = getSelectableCategories(categories, kind);
    if (_selectedCategoryId != null &&
        selectable.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId!;
    }
    final lainnya = selectable.where((c) => c.name.toLowerCase() == 'lainnya');
    if (lainnya.isNotEmpty) return lainnya.first.id;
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

  Future<void> _save(List<CategoryRecord> categories) async {
    final parsedAmount = parseNominalInput(_amountController.text);
    if (parsedAmount == null || !isValidAmount(parsedAmount)) {
      setState(() => _errorText = 'Masukkan nominal antara Rp 1 dan Rp 1 miliar.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final categoryId = _ensureCategoryForType(categories, _type);
    final rawNote = _noteController.text.trim();
    final note = rawNote.isNotEmpty
        ? rawNote
        : (_type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran');
    final repo = ref.read(repositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final existing = widget.existing;
      if (existing != null) {
        await repo.updateTransaction(
          existing.copyWith(
            type: _type,
            amount: parsedAmount,
            categoryId: categoryId,
            note: note,
            date: _selectedDate,
          ),
        );
      } else {
        final created = await repo.addTransaction(
          type: _type,
          amount: parsedAmount,
          categoryId: categoryId,
          note: note,
          date: _selectedDate,
          source: TransactionSource.form,
        );
        HapticFeedback.lightImpact();
        if (mounted) {
          Navigator.of(context).pop();
          showUndoSnackBar(
            messenger: messenger,
            message: 'Tercatat: ${created.note} ${formatHeroShort(created.amount)}',
            onUndo: () => repo.deleteTransaction(created.id),
          );
          return;
        }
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
    final repo = ref.read(repositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    await repo.deleteTransaction(existing.id);
    if (mounted) {
      Navigator.of(context).pop();
      showUndoSnackBar(
        messenger: messenger,
        message: 'Transaksi dihapus',
        onUndo: () => repo.restoreTransaction(existing),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final colors = context.appColors;
    if (existing != null && existing.goalId != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Transaksi Tabungan',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              UiStrings.savingsLockedMessage,
              style: TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    }

    final categories = ref.watch(categoriesProvider).value ?? const [];
    final settings = ref.watch(settingsProvider).value;
    final currentToday = ref.watch(todayProvider);
    final openingDate = settings?.openingDate ?? currentToday;
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final selectable = getSelectableCategories(categories, kind);
    final activeCategoryId = _ensureCategoryForType(categories, _type);
    final previewAmount = parseNominalInput(_amountController.text);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              existing == null ? 'Tambah transaksi' : 'Ubah transaksi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Pemasukan'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) {
                setState(() {
                  _type = selection.first;
                  _selectedCategoryId = null;
                });
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Nominal',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Contoh: 18rb atau 25000',
                helperText: previewAmount != null && isValidAmount(previewAmount)
                    ? 'Terbaca: ${formatFull(previewAmount)}'
                    : null,
              ),
              onChanged: (_) => setState(() => _errorText = null),
            ),
            const SizedBox(height: 16),
            Text(
              'Kategori',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: selectable.map((cat) {
                final selected = cat.id == activeCategoryId;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    iconDataForCategory(cat.icon),
                    size: 16,
                    color: selected ? colors.primary : colors.muted,
                  ),
                  label: Text(cat.name),
                  selectedColor: colors.primaryTint,
                  backgroundColor: colors.surface,
                  side: BorderSide(
                    color: selected ? colors.primary : colors.border,
                    width: selected ? 1.5 : 1,
                  ),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: selected ? colors.primary : colors.ink,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => setState(() => _selectedCategoryId = cat.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              'Catatan (opsional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteController,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Contoh: Kopi susu di kantin',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pickDate(openingDate, currentToday),
              icon: const Icon(Icons.calendar_today_rounded, size: 18),
              label: Text(
                'Tanggal: ${formatHistoryDayHeader(_selectedDate, currentToday)} (${formatShortDate(_selectedDate)})',
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.warmInk,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _saving ? null : () => _save(categories),
              child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
            ),
            if (existing != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : () => _delete(existing),
                icon: Icon(Icons.delete_outline_rounded, color: colors.warmInk),
                label: Text(
                  'Hapus transaksi',
                  style: TextStyle(color: colors.warmInk),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
