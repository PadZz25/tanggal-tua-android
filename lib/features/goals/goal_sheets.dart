import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/dates.dart';
import '../../domain/goals.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/savings.dart';
import '../../theme/app_theme.dart';

const _sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

Future<GoalRecord?> showGoalFormSheet(
  BuildContext context, {
  GoalRecord? existing,
}) {
  return showModalBottomSheet<GoalRecord>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (_) => _GoalFormSheet(existing: existing),
  );
}

Future<({int amount, int? milestoneReached})?> showGoalDepositSheet(
  BuildContext context, {
  required GoalRecord goal,
  required GoalMetrics metrics,
}) {
  return showModalBottomSheet<({int amount, int? milestoneReached})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (_) => _GoalDepositSheet(goal: goal, metrics: metrics),
  );
}

Future<int?> showGoalWithdrawSheet(
  BuildContext context, {
  required GoalRecord goal,
  required GoalMetrics metrics,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (_) => _GoalWithdrawSheet(goal: goal, metrics: metrics),
  );
}

Future<bool> showCompleteGoalConfirmSheet(
  BuildContext context, {
  required GoalRecord goal,
  required int saved,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (ctx) {
      final colors = ctx.appColors;
      return _ConfirmGoalSheet(
        title: 'Pakai untuk beli?',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tandai "${goal.name}" selesai dibeli? Tabungan ${formatFull(saved)} tetap tercatat dipakai dan target tidak bisa dihapus permanen.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ],
        ),
        confirmLabel: 'Pakai untuk beli',
        confirmColor: colors.primary,
        confirmForeground: colors.onPrimary,
      );
    },
  );
  return result == true;
}

Future<bool> showArchiveGoalConfirmSheet(
  BuildContext context, {
  required GoalRecord goal,
  required int saved,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (ctx) {
      final colors = ctx.appColors;
      final message = saved > 0
          ? 'Arsipkan "${goal.name}"? ${formatFull(saved)} akan otomatis dikembalikan ke saldo utama, riwayat tetap tersimpan.'
          : 'Arsipkan "${goal.name}"? Riwayat tetap tersimpan di arsip.';
      return _ConfirmGoalSheet(
        title: 'Arsipkan target?',
        body: Text(
          message,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.muted,
            height: 1.4,
          ),
        ),
        confirmLabel: 'Arsipkan',
        confirmColor: colors.primary,
        confirmForeground: colors.onPrimary,
      );
    },
  );
  return result == true;
}

Future<bool> showDeleteGoalConfirmSheet(
  BuildContext context, {
  required GoalRecord goal,
  required int txCount,
  required int saved,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (ctx) {
      final colors = ctx.appColors;
      final historyLine = txCount == 0
          ? 'Belum ada riwayat setoran atau penarikan.'
          : '$txCount riwayat setoran/penarikan ikut terhapus permanen.';
      final balanceLine = saved > 0
          ? '${formatFull(saved)} akan kembali ke saldo utama.'
          : (saved == 0
                ? 'Saldo utama tidak berubah.'
                : 'Saldo utama disesuaikan sebesar ${formatFull(-saved)}.');

      return _ConfirmGoalSheet(
        title: 'Hapus "${goal.name}"?',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              historyLine,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.ink,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              balanceLine,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.ink,
                height: 1.4,
              ),
            ),
            if (goal.status == GoalStatus.active) ...[
              const SizedBox(height: 10),
              Text(
                'Pilih Arsipkan jika ingin riwayat tetap tersimpan.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.muted,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
        confirmLabel: 'Hapus permanen',
        confirmColor: colors.warm,
        confirmForeground: Colors.white,
      );
    },
  );
  return result == true;
}

Future<bool> showDeleteGoalTxConfirmSheet(
  BuildContext context, {
  required TransactionRecord tx,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: _sheetShape,
    sheetAnimationStyle: sheetAnimationStyleFor(context),
    builder: (ctx) {
      final colors = ctx.appColors;
      final isDeposit = tx.type == TransactionType.expense;
      final label = isDeposit ? 'setoran' : 'penarikan';
      return _ConfirmGoalSheet(
        title: 'Hapus riwayat $label?',
        body: Text(
          'Hapus "${tx.note}" (${formatFull(tx.amount)})? Saldo utama dan progres target akan menyesuaikan.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.muted,
            height: 1.4,
          ),
        ),
        confirmLabel: 'Hapus',
        confirmColor: colors.warm,
        confirmForeground: Colors.white,
      );
    },
  );
  return result == true;
}

class _GoalSheetHeader extends StatelessWidget {
  const _GoalSheetHeader({required this.title, required this.onClose});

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

class _ConfirmGoalSheet extends StatelessWidget {
  const _ConfirmGoalSheet({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.confirmColor,
    required this.confirmForeground,
  });

  final String title;
  final Widget body;
  final String confirmLabel;
  final Color confirmColor;
  final Color confirmForeground;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GoalSheetHeader(
            title: title,
            onClose: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 12),
          body,
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: confirmColor,
                  foregroundColor: confirmForeground,
                  minimumSize: const Size(44, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(confirmLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalFormSheet extends ConsumerStatefulWidget {
  const _GoalFormSheet({this.existing});

  final GoalRecord? existing;

  @override
  ConsumerState<_GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends ConsumerState<_GoalFormSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late String _deadline;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _targetController = TextEditingController(
      text: existing != null ? existing.targetAmount.toString() : '',
    );
    _deadline = existing != null && daysBetween(today, existing.deadline) >= 1
        ? existing.deadline
        : addDays(today, 30);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final today = ref.read(todayProvider);
    final minDate = dateFromString(addDays(today, 1));
    final current = dateFromString(_deadline);
    final safeInitial = current.isBefore(minDate) ? minDate : current;
    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: minDate,
      lastDate: DateTime(minDate.year + 10, 12, 31),
      helpText: 'Pilih tenggat target',
    );
    if (picked != null && mounted) {
      setState(() {
        _deadline = toDateString(picked);
        _errorText = null;
      });
    }
  }

  Future<void> _save() async {
    final today = ref.read(todayProvider);
    final parsedTarget = parseNominalInput(_targetController.text);
    final validation = validateGoalInput(
      name: _nameController.text,
      targetAmount: parsedTarget,
      deadline: _deadline,
      today: today,
    );
    if (!validation.ok) {
      setState(() => _errorText = validation.error);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(repositoryProvider);
    try {
      final existing = widget.existing;
      final savedGoal = existing != null
          ? await repo.updateGoal(
              goalId: existing.id,
              name: _nameController.text,
              targetAmount: parsedTarget!,
              deadline: _deadline,
              today: today,
            )
          : await repo.createGoal(
              name: _nameController.text,
              targetAmount: parsedTarget!,
              deadline: _deadline,
              today: today,
            );
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop(savedGoal);
    } catch (err) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = err is ArgumentError
              ? (err.message?.toString() ?? 'Data target belum valid.')
              : (err is StateError
                    ? err.message
                    : 'Gagal menyimpan target. Coba lagi.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isEdit = widget.existing != null;
    final today = ref.watch(todayProvider);
    final daysLeft = daysBetween(today, _deadline);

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
            _GoalSheetHeader(
              title: isEdit ? 'Ubah target' : 'Buat target',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 14),
            Text(
              'Nama target',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Contoh: Dana darurat',
                counterText: '',
                fillColor: colors.bg,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Nominal target',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _targetController,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                hintText: 'Contoh: 500rb atau 1jt',
                fillColor: colors.bg,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _targetController,
              builder: (context, value, _) {
                final parsed = parseNominalInput(value.text);
                if (parsed == null ||
                    parsed < minGoalTarget ||
                    parsed > maxGoalTarget) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    formatFull(parsed),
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
            const SizedBox(height: 14),
            Text(
              'Tenggat',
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
                onTap: _pickDeadline,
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
                            daysLeft > 0
                                ? '${formatShortDate(_deadline)} ($daysLeft hari lagi)'
                                : formatShortDate(_deadline),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalDepositSheet extends ConsumerStatefulWidget {
  const _GoalDepositSheet({
    required this.goal,
    required this.metrics,
  });

  final GoalRecord goal;
  final GoalMetrics metrics;

  @override
  ConsumerState<_GoalDepositSheet> createState() => _GoalDepositSheetState();
}

class _GoalDepositSheetState extends ConsumerState<_GoalDepositSheet> {
  late final TextEditingController _amountController;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final homeState = ref.read(homeStateProvider);
    final currentBalance = homeState?.currentBalance ?? 0;
    final parsed = parseNominalInput(_amountController.text);
    if (parsed == null) {
      setState(() => _errorText = 'Masukkan nominal yang valid.');
      return;
    }
    final validation = validateGoalDeposit(
      amount: parsed,
      currentBalance: currentBalance,
    );
    if (!validation.ok) {
      setState(() => _errorText = validation.error);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(repositoryProvider);
    final today = ref.read(todayProvider);
    try {
      final res = await repo.depositToGoal(
        goalId: widget.goal.id,
        amount: parsed,
        today: today,
      );
      HapticFeedback.lightImpact();
      if (mounted) {
        Navigator.of(context).pop((
          amount: parsed,
          milestoneReached: res.milestoneReached,
        ));
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = err is ArgumentError
              ? (err.message?.toString() ?? 'Nominal belum valid.')
              : (err is StateError ? err.message : 'Gagal menyisihkan.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final homeState = ref.watch(homeStateProvider);
    final currentBalance = homeState?.currentBalance ?? 0;
    final spentToday = homeState?.spentToday ?? 0;
    final daysLeft = homeState?.daysLeft ?? 0;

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
            _GoalSheetHeader(
              title: 'Sisihkan ke ${widget.goal.name}',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 8),
            Text(
              widget.metrics.remaining > 0
                  ? 'Sisa uang: ${formatFull(currentBalance)} · Kurang ${formatFull(widget.metrics.remaining)}'
                  : 'Sisa uang: ${formatFull(currentBalance)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                labelText: 'Nominal setoran',
                hintText: 'Contoh: 50rb',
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
                if (parsed == null || parsed <= 0 || daysLeft <= 0) {
                  return const SizedBox.shrink();
                }
                final preview = previewGoalDepositAllowance(
                  currentBalance: currentBalance,
                  spentToday: spentToday,
                  daysLeft: daysLeft,
                  depositAmount: parsed,
                );
                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Jatah hari ini: ${formatShort(preview.before.remainingToday, withPrefix: true)} \u2192 ${formatShort(preview.after.remainingToday, withPrefix: true)}',
                    style: TextStyle(
                      fontSize: 13,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Menyimpan...' : 'Sisihkan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalWithdrawSheet extends ConsumerStatefulWidget {
  const _GoalWithdrawSheet({
    required this.goal,
    required this.metrics,
  });

  final GoalRecord goal;
  final GoalMetrics metrics;

  @override
  ConsumerState<_GoalWithdrawSheet> createState() => _GoalWithdrawSheetState();
}

class _GoalWithdrawSheetState extends ConsumerState<_GoalWithdrawSheet> {
  late final TextEditingController _amountController;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final parsed = parseNominalInput(_amountController.text);
    if (parsed == null) {
      setState(() => _errorText = 'Masukkan nominal yang valid.');
      return;
    }
    final validation = validateGoalWithdraw(
      amount: parsed,
      saved: widget.metrics.saved,
    );
    if (!validation.ok) {
      setState(() => _errorText = validation.error);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(repositoryProvider);
    final today = ref.read(todayProvider);
    try {
      await repo.withdrawFromGoal(
        goalId: widget.goal.id,
        amount: parsed,
        today: today,
      );
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop(parsed);
    } catch (err) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorText = err is ArgumentError
              ? (err.message?.toString() ?? 'Nominal belum valid.')
              : (err is StateError ? err.message : 'Gagal menarik tabungan.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final saved = widget.metrics.saved;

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
            _GoalSheetHeader(
              title: 'Tarik dari ${widget.goal.name}',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 8),
            Text(
              'Terkumpul: ${formatFull(saved)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                labelText: 'Nominal penarikan',
                hintText: 'Contoh: 25rb',
                fillColor: colors.bg,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            if (saved > 0) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  container: true,
                  button: true,
                  label: 'Tarik semua ${formatFull(saved)}',
                  child: Material(
                    color: colors.primaryTint,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () {
                        setState(() {
                          _amountController.text = saved.toString();
                          _errorText = null;
                        });
                      },
                      child: ExcludeSemantics(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                'Tarik semua (${formatShort(saved, withPrefix: true)})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Menyimpan...' : 'Tarik'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
