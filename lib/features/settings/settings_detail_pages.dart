import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/export_import.dart';
import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/reminder.dart';
import '../../services/backup_export_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/payday_schedule_control.dart';
import '../../widgets/segmented_control.dart';

Future<bool> showReplaceImportConfirmDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: const Text('Ganti semua data?'),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Seluruh transaksi, template, target, anggaran, dan pengaturan di perangkat ini akan diganti dengan isi berkas cadangan.',
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.appColors.warm,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, ganti semua'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

bool _isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.25;

class _SettingsDetailScaffold extends StatelessWidget {
  const _SettingsDetailScaffold({
    required this.title,
    required this.children,
    this.listKey,
  });

  final String title;
  final List<Widget> children;
  final Key? listKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: ListView(
              key: listKey,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Semantics(
                  container: true,
                  child: _DetailHeader(title: title),
                ),
                const SizedBox(height: 16),
                ...children,
              ],
            ),
          ),
          const AppToastOverlay(bottomOffset: 16),
        ],
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton.outlined(
            tooltip: 'Kembali',
            style: IconButton.styleFrom(
              side: BorderSide(color: colors.border),
              backgroundColor: colors.surface,
              padding: EdgeInsets.zero,
            ),
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).pop();
            },
            icon: Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: colors.ink,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: colors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text, {this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: color ?? context.appColors.ink,
      ),
    );
  }
}

class ThemeSettingsPage extends ConsumerWidget {
  const ThemeSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final theme =
        ref.watch(settingsProvider.select((s) => s.value?.theme)) ??
        ThemePreference.system;

    return _SettingsDetailScaffold(
      title: 'Tampilan',
      listKey: const PageStorageKey<String>('settings_theme_list'),
      children: [
        _SettingsCard(
          children: [
            Text(
              'Pilih tema terang, gelap, atau ikuti pengaturan HP.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            AppSegmentedControl<ThemePreference>(
              variant: AppSegmentedVariant.primaryChecked,
              segments: const [
                (value: ThemePreference.system, label: 'Sistem'),
                (value: ThemePreference.light, label: 'Terang'),
                (value: ThemePreference.dark, label: 'Gelap'),
              ],
              selected: theme,
              onChanged: (next) async {
                await ref.read(repositoryProvider).updateSettings(
                  SettingsEntriesCompanion(theme: Value(next.name)),
                );
                ref
                    .read(toastProvider.notifier)
                    .show(message: 'Tema tampilan diperbarui');
              },
            ),
          ],
        ),
      ],
    );
  }
}

class PaydaySettingsPage extends ConsumerStatefulWidget {
  const PaydaySettingsPage({super.key});

  @override
  ConsumerState<PaydaySettingsPage> createState() => _PaydaySettingsPageState();
}

class _PaydaySettingsPageState extends ConsumerState<PaydaySettingsPage> {
  String? _dateDraft;
  String? _dateError;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final currentToday = ref.watch(todayProvider);
    final schedule = ref.watch(
      settingsProvider.select((s) {
        final v = s.value;
        if (v == null) return null;
        return (
          nextPayday: v.nextPayday,
          repeat: v.paydayRepeat,
          paydayWeekday: v.paydayWeekday,
        );
      }),
    );

    if (schedule == null) {
      return const _SettingsDetailScaffold(
        title: 'Jadwal kiriman',
        children: [Center(child: CircularProgressIndicator())],
      );
    }

    final effectiveDate = _dateDraft ?? schedule.nextPayday;
    final currentWeekday =
        schedule.paydayWeekday ?? getIsoWeekday(currentToday);

    Future<void> handleRepeatChange(PaydayRepeat mode) async {
      setState(() => _dateError = null);
      final repo = ref.read(repositoryProvider);
      if (mode == PaydayRepeat.weekly) {
        final computedNext = getNextWeeklyPayday(currentToday, currentWeekday);
        await repo.updateSettings(
          SettingsEntriesCompanion(
            paydayRepeat: const Value('weekly'),
            paydayWeekday: Value(currentWeekday),
            paydayDay: const Value(null),
            nextPayday: Value(computedNext),
          ),
        );
        _dateDraft = null;
      } else {
        final candidate = daysBetween(currentToday, effectiveDate) > 0
            ? effectiveDate
            : defaultNextPayday(currentToday);
        await repo.updateSettings(
          SettingsEntriesCompanion(
            paydayRepeat: Value(mode.name),
            paydayDay: Value(
              mode == PaydayRepeat.monthly
                  ? parseDateParts(candidate).day
                  : null,
            ),
            paydayWeekday: const Value(null),
            nextPayday: Value(candidate),
          ),
        );
        _dateDraft = candidate;
      }
      ref
          .read(toastProvider.notifier)
          .show(message: UiStrings.paydayScheduleUpdated);
    }

    Future<void> handleWeekdayChange(int weekday) async {
      setState(() => _dateError = null);
      final computedNext = getNextWeeklyPayday(currentToday, weekday);
      await ref.read(repositoryProvider).updateSettings(
        SettingsEntriesCompanion(
          paydayRepeat: const Value('weekly'),
          paydayWeekday: Value(weekday),
          paydayDay: const Value(null),
          nextPayday: Value(computedNext),
        ),
      );
      _dateDraft = null;
      ref
          .read(toastProvider.notifier)
          .show(message: UiStrings.paydayScheduleUpdated);
    }

    Future<void> handleSaveDate() async {
      if (daysBetween(currentToday, effectiveDate) <= 0) {
        setState(() => _dateError = 'Pilih tanggal kiriman setelah hari ini');
        ref
            .read(toastProvider.notifier)
            .show(message: 'Pilih tanggal kiriman setelah hari ini');
        return;
      }
      setState(() => _dateError = null);
      final paydayDay = schedule.repeat == PaydayRepeat.monthly
          ? parseDateParts(effectiveDate).day
          : null;
      await ref.read(repositoryProvider).updateSettings(
        SettingsEntriesCompanion(
          nextPayday: Value(effectiveDate),
          paydayRepeat: Value(schedule.repeat.name),
          paydayDay: Value(paydayDay),
          paydayWeekday: const Value(null),
        ),
      );
      _dateDraft = null;
      ref
          .read(toastProvider.notifier)
          .show(message: UiStrings.paydayScheduleUpdated);
    }

    return _SettingsDetailScaffold(
      title: 'Jadwal kiriman',
      listKey: const PageStorageKey<String>('settings_payday_list'),
      children: [
        _SettingsCard(
          children: [
            Text(
              'Dipakai untuk membagi sisa uang jadi jatah harian.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            PaydayScheduleControl(
              today: currentToday,
              paydayRepeat: schedule.repeat,
              paydayWeekday: currentWeekday,
              nextPayday: effectiveDate,
              dateLabel: 'Tanggal kiriman',
              dateError: _dateError,
              onRepeatChange: handleRepeatChange,
              onWeekdayChange: handleWeekdayChange,
              onDateChange: (val) {
                setState(() {
                  _dateDraft = val;
                  _dateError = null;
                });
              },
            ),
            if (schedule.repeat != PaydayRepeat.weekly) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: handleSaveDate,
                  child: const Text('Simpan jadwal kiriman'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class BalanceAndLimitSettingsPage extends StatelessWidget {
  const BalanceAndLimitSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SettingsDetailScaffold(
      title: 'Saldo & batas',
      listKey: PageStorageKey<String>('settings_balance_list'),
      children: [
        _BalanceAdjustmentCard(),
        SizedBox(height: 14),
        _TanggalTuaThresholdCard(),
      ],
    );
  }
}

class _BalanceAdjustmentCard extends ConsumerStatefulWidget {
  const _BalanceAdjustmentCard();

  @override
  ConsumerState<_BalanceAdjustmentCard> createState() =>
      _BalanceAdjustmentCardState();
}

class _BalanceAdjustmentCardState
    extends ConsumerState<_BalanceAdjustmentCard> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit(int currentBalance) async {
    final parsed = parseNominalInput(_ctrl.text);
    if (parsed == null || parsed < 0 || parsed > maxAmount) {
      setState(
        () => _error = 'Masukkan saldo nyata antara Rp 0 sampai Rp 1.000.000.000',
      );
      return;
    }
    if ((parsed - currentBalance).abs() > maxAmount) {
      setState(
        () => _error =
            'Selisih penyesuaian melebihi batas maksimal Rp 1.000.000.000',
      );
      return;
    }
    setState(() => _error = null);
    final tx = await ref.read(repositoryProvider).addBalanceAdjustment(
      currentBalance: currentBalance,
      targetBalance: parsed,
      date: ref.read(todayProvider),
    );
    _ctrl.clear();
    final toast = ref.read(toastProvider.notifier);
    if (tx == null) {
      toast.show(message: 'Saldomu sudah sama dengan angka tersebut');
      return;
    }
    toast.show(message: 'Saldo disesuaikan menjadi ${formatFull(parsed)}');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final stackControls = _isLargeText(context);
    final currentBalance = ref.watch(
      homeStateProvider.select((h) => h?.currentBalance),
    );
    if (currentBalance == null) return const SizedBox.shrink();

    final field = TextField(
      controller: _ctrl,
      keyboardType: TextInputType.text,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _submit(currentBalance),
      decoration: InputDecoration(
        hintText: 'Contoh: 420rb',
        fillColor: colors.bg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );

    final button = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: stackControls
            ? const Size(double.infinity, 48)
            : const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: () => _submit(currentBalance),
      child: const Text('Sesuaikan'),
    );

    return _SettingsCard(
      children: [
        const _CardTitle('Koreksi saldo'),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 13, color: colors.muted),
            children: [
              const TextSpan(text: 'Saldo tercatat: '),
              TextSpan(
                text: formatFull(currentBalance),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Selisihnya dicatat sebagai penyesuaian, riwayat lama tetap utuh.',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Saldo nyata sekarang',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        if (stackControls) ...[
          field,
          const SizedBox(height: 8),
          button,
        ] else
          Row(
            children: [
              Expanded(child: field),
              const SizedBox(width: 8),
              button,
            ],
          ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.warmInk,
            ),
          ),
        ],
      ],
    );
  }
}

class _TanggalTuaThresholdCard extends ConsumerStatefulWidget {
  const _TanggalTuaThresholdCard();

  @override
  ConsumerState<_TanggalTuaThresholdCard> createState() =>
      _TanggalTuaThresholdCardState();
}

class _TanggalTuaThresholdCardState
    extends ConsumerState<_TanggalTuaThresholdCard> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseNominalInput(_ctrl.text);
    if (amount == null || amount < 1000 || amount > maxAmount) {
      setState(() => _error = 'Minimal Rp 1.000 sampai Rp 1.000.000.000.');
      return;
    }
    setState(() => _error = null);
    await ref.read(repositoryProvider).updateSettings(
      SettingsEntriesCompanion(tanggalTuaThreshold: Value(amount)),
    );
    _ctrl.clear();
    ref
        .read(toastProvider.notifier)
        .show(message: 'Batas Mode Tanggal Tua diperbarui');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final stackControls = _isLargeText(context);
    final threshold = ref.watch(
      settingsProvider.select((s) => s.value?.tanggalTuaThreshold),
    );
    if (threshold == null) return const SizedBox.shrink();

    final field = TextField(
      controller: _ctrl,
      keyboardType: TextInputType.text,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _save(),
      decoration: InputDecoration(
        hintText: 'Contoh: 30rb',
        fillColor: colors.bg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );

    final button = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: stackControls
            ? const Size(double.infinity, 48)
            : const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: _save,
      child: const Text('Simpan'),
    );

    return _SettingsCard(
      children: [
        const _CardTitle('Batas Mode Tanggal Tua'),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 13, color: colors.muted),
            children: [
              const TextSpan(text: 'Batas saat ini: '),
              TextSpan(
                text: formatFull(threshold),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Mode Tanggal Tua aktif saat jatah awal harian di bawah angka ini, atau sisa hari ini tinggal 20% atau kurang.',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 12),
        if (stackControls) ...[
          field,
          const SizedBox(height: 8),
          button,
        ] else
          Row(
            children: [
              Expanded(child: field),
              const SizedBox(width: 8),
              button,
            ],
          ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(
            _error!,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.warmInk,
            ),
          ),
        ],
      ],
    );
  }
}

class TemplatesSettingsPage extends ConsumerWidget {
  const TemplatesSettingsPage({super.key});

  Future<void> _editTemplate(
    BuildContext context,
    WidgetRef ref, [
    TemplateRecord? existing,
  ]) async {
    final expenseCats = ref.read(
      selectableCategoriesProvider(CategoryKind.expense),
    );
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toString() : '',
    );
    var catId =
        existing?.categoryId ??
        (expenseCats.any((c) => c.id == 'cat-jajan')
            ? 'cat-jajan'
            : (expenseCats.isNotEmpty ? expenseCats.first.id : 'cat-jajan'));
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      sheetAnimationStyle: sheetAnimationStyleFor(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final colors = ctx.appColors;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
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
                          existing == null ? 'Tambah Template' : 'Ubah Template',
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
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(Icons.close_rounded, color: colors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: labelCtrl,
                    maxLength: 40,
                    decoration: InputDecoration(
                      labelText: 'Nama template',
                      hintText: 'Contoh: Makan siang',
                      counterText: '',
                      fillColor: colors.bg,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nominal',
                      hintText: 'Contoh: 15rb',
                      fillColor: colors.bg,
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
                            selected: cat.id == catId,
                            onTap: () => setModalState(() => catId = cat.id),
                          ),
                        )
                        .toList(),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.warmInk,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () async {
                          final label = labelCtrl.text.trim();
                          final amount = parseNominalInput(amountCtrl.text);
                          if (label.isEmpty ||
                              amount == null ||
                              !isValidAmount(amount)) {
                            setModalState(
                              () => error =
                                  'Isi nama dan nominal yang wajar (mis. 12rb).',
                            );
                            return;
                          }
                          final repo = ref.read(repositoryProvider);
                          if (existing == null) {
                            await repo.addTemplate(
                              label: label,
                              amount: amount,
                              categoryId: catId,
                            );
                            ref
                                .read(toastProvider.notifier)
                                .show(message: 'Template $label ditambahkan');
                          } else {
                            await repo.updateTemplate(
                              existing.copyWith(
                                label: label,
                                amount: amount,
                                categoryId: catId,
                              ),
                            );
                            ref
                                .read(toastProvider.notifier)
                                .show(message: 'Template $label diperbarui');
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        child: const Text('Simpan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _moveTemplate(
    WidgetRef ref,
    List<TemplateRecord> templates,
    int index,
    int delta,
  ) async {
    final target = index + delta;
    if (target < 0 || target >= templates.length) return;
    final list = [...templates];
    final item = list.removeAt(index);
    list.insert(target, item);
    await ref.read(repositoryProvider).reorderTemplates(list);
  }

  Widget _buildActionsRow(
    BuildContext context,
    WidgetRef ref,
    List<TemplateRecord> templates,
    int index,
  ) {
    final colors = context.appColors;
    final tpl = templates[index];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Geser template ${tpl.label} ke atas',
            padding: EdgeInsets.zero,
            onPressed: index == 0
                ? null
                : () => _moveTemplate(ref, templates, index, -1),
            icon: const Icon(Icons.arrow_upward_rounded, size: 17),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Geser template ${tpl.label} ke bawah',
            padding: EdgeInsets.zero,
            onPressed: index == templates.length - 1
                ? null
                : () => _moveTemplate(ref, templates, index, 1),
            icon: const Icon(Icons.arrow_downward_rounded, size: 17),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Ubah template ${tpl.label}',
            padding: EdgeInsets.zero,
            onPressed: () => _editTemplate(context, ref, tpl),
            icon: const Icon(Icons.edit_outlined, size: 17),
          ),
        ),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: 'Hapus template ${tpl.label}',
            padding: EdgeInsets.zero,
            onPressed: () async {
              final repo = ref.read(repositoryProvider);
              await repo.deleteTemplate(tpl.id);
              ref
                  .read(toastProvider.notifier)
                  .show(
                    message: 'Template ${tpl.label} dihapus',
                    onUndo: () => repo.restoreTemplate(tpl),
                  );
            },
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 17,
              color: colors.warmInk,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final largeText = _isLargeText(context);
    final templates = ref.watch(templatesProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);

    final addButton = Material(
      color: colors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.borderControl),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _editTemplate(context, ref),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 17, color: colors.ink),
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
    );

    return _SettingsDetailScaffold(
      title: 'Template cepat',
      listKey: const PageStorageKey<String>('settings_templates_list'),
      children: [
        _SettingsCard(
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 10,
              children: [
                Text(
                  '3 template teratas tampil di Beranda.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
                addButton,
              ],
            ),
            const SizedBox(height: 12),
            if (templates.isEmpty)
              Text(
                'Belum ada template. Ketuk Tambah untuk membuat pintasan.',
                style: TextStyle(fontSize: 13, color: colors.muted),
              )
            else
              for (var i = 0; i < templates.length; i++) ...[
                if (i > 0) Divider(height: 1, color: colors.borderSoft),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: largeText
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text.rich(
                              TextSpan(
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                ),
                                children: [
                                  TextSpan(text: '${templates[i].label} · '),
                                  TextSpan(
                                    text: formatShort(templates[i].amount),
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${catMap[templates[i].categoryId]?.name ?? 'Lainnya'} · dipakai ${templates[i].usageCount}x',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: _buildActionsRow(
                                context,
                                ref,
                                templates,
                                i,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: colors.ink,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '${templates[i].label} · ',
                                        ),
                                        TextSpan(
                                          text: formatShort(
                                            templates[i].amount,
                                          ),
                                          style: TextStyle(
                                            color: colors.primary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${catMap[templates[i].categoryId]?.name ?? 'Lainnya'} · dipakai ${templates[i].usageCount}x',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _buildActionsRow(context, ref, templates, i),
                          ],
                        ),
                ),
              ],
          ],
        ),
      ],
    );
  }
}

class ReminderSettingsPage extends ConsumerStatefulWidget {
  const ReminderSettingsPage({super.key});

  @override
  ConsumerState<ReminderSettingsPage> createState() =>
      _ReminderSettingsPageState();
}

class _ReminderSettingsPageState extends ConsumerState<ReminderSettingsPage>
    with WidgetsBindingObserver {
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissionIfEnabled();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissionIfEnabled();
    }
  }

  Future<void> _checkPermissionIfEnabled() async {
    final enabled =
        ref.read(settingsProvider).value?.reminderEnabled ?? false;
    if (!enabled) {
      if (_permissionDenied && mounted) {
        setState(() => _permissionDenied = false);
      }
      return;
    }
    final granted = await ref
        .read(reminderNotificationClientProvider)
        .areNotificationsEnabled();
    if (mounted && _permissionDenied != !granted) {
      setState(() => _permissionDenied = !granted);
    }
  }

  Future<void> _syncNow({
    required bool enabled,
    required String reminderTime,
  }) async {
    final isLoggedToday = ref.read(streakProvider).isLoggedToday;
    final now = ref.read(clockProvider)();
    await ref
        .read(reminderSyncCoordinatorProvider)
        .sync(
          enabled: enabled,
          reminderTime: reminderTime,
          isLoggedToday: isLoggedToday,
          now: now,
        );
  }

  Future<void> _toggleReminder(bool nextValue, String reminderTime) async {
    final repo = ref.read(repositoryProvider);
    final client = ref.read(reminderNotificationClientProvider);
    final toast = ref.read(toastProvider.notifier);

    if (!nextValue) {
      await repo.updateSettings(
        const SettingsEntriesCompanion(reminderEnabled: Value(false)),
      );
      await _syncNow(enabled: false, reminderTime: reminderTime);
      if (mounted) setState(() => _permissionDenied = false);
      toast.show(message: 'Pengingat harian dimatikan');
      return;
    }

    final granted = await client.requestPermission();
    if (!granted) {
      await repo.updateSettings(
        const SettingsEntriesCompanion(reminderEnabled: Value(false)),
      );
      await _syncNow(enabled: false, reminderTime: reminderTime);
      if (mounted) setState(() => _permissionDenied = true);
      return;
    }

    await repo.updateSettings(
      const SettingsEntriesCompanion(reminderEnabled: Value(true)),
    );
    await _syncNow(enabled: true, reminderTime: reminderTime);
    if (mounted) setState(() => _permissionDenied = false);
    toast.show(message: 'Pengingat harian aktif · $reminderTime');
  }

  Future<void> _pickTime(bool enabled, String currentTime) async {
    final parts = parseTimeParts(currentTime) ?? (hour: 20, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts.hour, minute: parts.minute),
      helpText: 'Pilih jam pengingat harian',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await ref.read(repositoryProvider).updateSettings(
      SettingsEntriesCompanion(reminderTime: Value(formatted)),
    );
    if (enabled) {
      await _syncNow(enabled: true, reminderTime: formatted);
    }
    ref
        .read(toastProvider.notifier)
        .show(message: 'Jam pengingat diubah ke $formatted');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cfg = ref.watch(
      settingsProvider.select((s) {
        final v = s.value;
        return (
          enabled: v?.reminderEnabled ?? false,
          time: v?.reminderTime ?? '20:00',
        );
      }),
    );
    final isLoggedToday = ref.watch(
      streakProvider.select((s) => s.isLoggedToday),
    );
    ref.watch(currentMinutesProvider);
    final nextCaption = cfg.enabled
        ? formatNextReminderCaption(
            now: ref.read(clockProvider)(),
            reminderTime: cfg.time,
            isLoggedToday: isLoggedToday,
          )
        : null;

    return _SettingsDetailScaffold(
      title: 'Pengingat',
      listKey: const PageStorageKey<String>('settings_reminder_list'),
      children: [
        _SettingsCard(
          children: [
            Semantics(
              container: true,
              child: Text(
                'Notifikasi harian lokal di perangkat ini.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: colors.muted,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              container: true,
              child: MergeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pengingat harian',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      Switch(
                        key: const ValueKey('reminder_enabled_switch'),
                        value: cfg.enabled,
                        onChanged: (next) => _toggleReminder(next, cfg.time),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              container: true,
              button: true,
              label: 'Jam pengingat ${cfg.time}. Ketuk untuk ubah',
              child: Material(
                color: colors.bg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colors.borderControl),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _pickTime(cfg.enabled, cfg.time),
                  child: ExcludeSemantics(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Jam pengingat',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                ),
                              ),
                            ),
                            Text(
                              cfg.time,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: colors.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.schedule_rounded,
                              size: 18,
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
            if (nextCaption != null) ...[
              const SizedBox(height: 8),
              Semantics(
                container: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    nextCaption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
            if (_permissionDenied) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.statusHabisBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Izin notifikasi belum aktif. Aktifkan di Pengaturan HP.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.warmInk,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: colors.warmInk,
                          side: BorderSide(color: colors.warmInk),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => ref
                            .read(androidPlatformServiceProvider)
                            .openNotificationSettings(),
                        child: const Text('Buka pengaturan'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class DataBackupSettingsPage extends ConsumerStatefulWidget {
  const DataBackupSettingsPage({super.key});

  @override
  ConsumerState<DataBackupSettingsPage> createState() =>
      _DataBackupSettingsPageState();
}

class _DataBackupSettingsPageState
    extends ConsumerState<DataBackupSettingsPage> {
  bool _busy = false;
  ImportMode _importMode = ImportMode.merge;
  String? _importStatus;
  String? _importError;
  bool _confirmingReset = false;

  Future<void> _exportFile({required bool isCsv}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final db = ref.read(databaseProvider);
      final repo = ref.read(repositoryProvider);
      final today = ref.read(todayProvider);
      final shareFiles = ref.read(shareFilesProvider);
      final outcome = isCsv
          ? await exportAndShareCsv(
              db: db,
              today: today,
              shareFiles: shareFiles,
            )
          : await ref.read(jsonBackupExporterProvider)(
              db: db,
              repo: repo,
              today: today,
              shareFiles: shareFiles,
            );
      if (mounted) {
        final toast = ref.read(toastProvider.notifier);
        switch (outcome) {
          case BackupExportOutcome.shared:
            toast.show(
              message: isCsv
                  ? 'Berkas CSV berhasil dibagikan'
                  : 'Cadangan JSON berhasil dibagikan',
            );
          case BackupExportOutcome.dismissed:
            toast.show(message: 'Ekspor dibatalkan');
          case BackupExportOutcome.failed:
            toast.show(message: 'Gagal menyiapkan berkas ekspor.');
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importJson() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _importError = null;
      _importStatus = null;
    });
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih berkas cadangan JSON',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked == null) return;
      final raw = utf8.decode(await picked.readAsBytes());
      if (!mounted) return;

      if (_importMode == ImportMode.replace) {
        final confirmed = await showReplaceImportConfirmDialog(context);
        if (!confirmed || !mounted) return;
      }

      final db = ref.read(databaseProvider);
      final count = await importFromJson(db, raw, _importMode);
      if (mounted) {
        setState(() {
          _importStatus =
              'Berhasil memulihkan data ($count transaksi diproses).';
        });
        ref
            .read(toastProvider.notifier)
            .show(message: 'Data cadangan berhasil dipulihkan');
      }
    } on FormatException catch (err) {
      if (mounted) setState(() => _importError = err.message);
    } catch (_) {
      if (mounted) {
        setState(() => _importError = 'Gagal membaca berkas cadangan.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResetAll() async {
    await ref.read(repositoryProvider).resetAllData(ref.read(todayProvider));
    if (mounted) {
      setState(() => _confirmingReset = false);
      ref
          .read(toastProvider.notifier)
          .show(message: 'Semua data telah dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final lastExportAt = ref.watch(
      settingsProvider.select((s) => s.value?.lastExportAt),
    );
    final currentToday = ref.watch(todayProvider);

    return _SettingsDetailScaffold(
      title: 'Cadangan & data',
      listKey: const PageStorageKey<String>('settings_data_list'),
      children: [
        _SettingsCard(
          children: [
            const _CardTitle('Ekspor cadangan'),
            const SizedBox(height: 6),
            Text(
              'Cadangan terakhir: ${formatLastBackupLabel(lastExportAt, currentToday)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Berkas tidak terenkripsi, simpan di folder pribadimu.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.bg,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: _busy ? null : () => _exportFile(isCsv: false),
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text(
                      'Ekspor JSON',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.bg,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: _busy ? null : () => _exportFile(isCsv: true),
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text(
                      'Ekspor CSV',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          children: [
            const _CardTitle('Impor cadangan'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ImportModeButton(
                    label: 'Gabungkan',
                    selected: _importMode == ImportMode.merge,
                    destructive: false,
                    onTap: () => setState(() => _importMode = ImportMode.merge),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ImportModeButton(
                    label: 'Ganti semua',
                    selected: _importMode == ImportMode.replace,
                    destructive: true,
                    onTap: () =>
                        setState(() => _importMode = ImportMode.replace),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _importMode == ImportMode.replace
                  ? 'Semua data di perangkat ini akan diganti dengan isi berkas.'
                  : 'Data dari berkas ditambahkan tanpa menghapus yang ada.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: _importMode == ImportMode.replace
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: _importMode == ImportMode.replace
                    ? colors.warmInk
                    : colors.muted,
              ),
            ),
            const SizedBox(height: 10),
            _DashedPickFileButton(
              onTap: _busy ? null : _importJson,
            ),
            if (_importStatus != null) ...[
              const SizedBox(height: 8),
              Text(
                _importStatus!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ],
            if (_importError != null) ...[
              const SizedBox(height: 8),
              Text(
                _importError!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.warmInk,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          children: [
            _CardTitle('Hapus semua data', color: colors.warmInk),
            const SizedBox(height: 4),
            Text(
              'Menghapus seluruh catatan, target, anggaran, dan pengaturan secara permanen.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 12),
            if (!_confirmingReset)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.warmInk,
                  side: BorderSide(color: colors.warmInk),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: () => setState(() => _confirmingReset = true),
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                label: const Text('Hapus semua data'),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.warmInk),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      UiStrings.deleteAllConfirm,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(44, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () =>
                                setState(() => _confirmingReset = false),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.warm,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(44, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _confirmResetAll,
                            child: const Text('Ya, hapus total'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ImportModeButton extends StatelessWidget {
  const _ImportModeButton({
    required this.label,
    required this.selected,
    required this.destructive,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(14);
    final selectedBg = destructive ? colors.statusHabisBg : colors.primaryTint;
    final selectedAccent = destructive ? colors.warmInk : colors.primary;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? selectedBg : colors.bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? selectedAccent : colors.borderControl,
            width: selected && destructive ? 1.4 : 1.0,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? selectedAccent : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedPickFileButton extends StatelessWidget {
  const _DashedPickFileButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return CustomPaint(
      painter: _DashedRoundedRectPainter(color: colors.borderControl),
      child: Material(
        color: colors.bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.upload_rounded, size: 17, color: colors.ink),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Pilih berkas JSON',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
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

class _DashedRoundedRectPainter extends CustomPainter {
  const _DashedRoundedRectPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(18),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 6.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
