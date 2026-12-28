import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database.dart';
import '../../data/export_import.dart';
import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/segmented_control.dart';

void _showSettingsSnack(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
  );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(settingsProvider.select((s) => s.value != null));
    if (!ready) {
      return const Center(child: CircularProgressIndicator());
    }
    final colors = context.appColors;

    return SafeArea(
      child: ListView(
        key: const PageStorageKey<String>('settings_list'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Text(
            'Pengaturan',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 16),
          const _ThemeSection(),
          const SizedBox(height: 20),
          const _FinanceSection(),
          const SizedBox(height: 20),
          const _TemplatesSection(),
          const SizedBox(height: 20),
          const _DataSection(),
          const SizedBox(height: 20),
          const _AboutSection(),
        ],
      ),
    );
  }
}

class _ThemeSection extends ConsumerWidget {
  const _ThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme =
        ref.watch(settingsProvider.select((s) => s.value?.theme)) ??
        ThemePreference.system;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Tampilan'),
        const SizedBox(height: 8),
        AppSegmentedControl<ThemePreference>(
          segments: const [
            (value: ThemePreference.system, label: 'Sistem'),
            (value: ThemePreference.light, label: 'Terang'),
            (value: ThemePreference.dark, label: 'Gelap'),
          ],
          selected: theme,
          onChanged: (next) => ref
              .read(repositoryProvider)
              .updateSettings(
                SettingsEntriesCompanion(theme: Value(next.name)),
              ),
        ),
      ],
    );
  }
}

class _FinanceSection extends ConsumerWidget {
  const _FinanceSection();

  String _repeatLabel(
    PaydayRepeat repeat,
    String nextPayday,
    int? paydayDay,
    int? paydayWeekday,
  ) {
    return switch (repeat) {
      PaydayRepeat.none => 'Sekali saja',
      PaydayRepeat.monthly =>
        'Ulangi tiap bulan (tgl ${paydayDay ?? parseDateParts(nextPayday).day})',
      PaydayRepeat.weekly =>
        'Ulangi tiap minggu (${daysFullId[(paydayWeekday ?? getIsoWeekday(nextPayday)) - 1]})',
    };
  }

  Future<void> _editPayday(
    BuildContext context,
    WidgetRef ref,
    ({
      String nextPayday,
      PaydayRepeat repeat,
      int? paydayDay,
      int? paydayWeekday,
    }) schedule,
  ) async {
    final currentToday = ref.read(todayProvider);
    var nextPayday = schedule.nextPayday;
    var repeat = schedule.repeat;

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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Jadwal kiriman',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.calendar_today_rounded,
                      color: colors.primary,
                    ),
                    title: Text(
                      formatWeekdayShortDate(nextPayday),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    trailing: const Text('Ubah'),
                    onTap: () async {
                      final tomorrow = dateFromString(addDays(currentToday, 1));
                      final initial = dateFromString(nextPayday);
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate:
                            initial.isBefore(tomorrow) ? tomorrow : initial,
                        firstDate: tomorrow,
                        lastDate: DateTime(tomorrow.year + 2, 12, 31),
                      );
                      if (picked != null) {
                        setModalState(() => nextPayday = toDateString(picked));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: SwitchListTile(
                    title: const Text(
                      'Ulangi tiap bulan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: repeat == PaydayRepeat.weekly
                        ? const Text(
                            'Saat ini memakai jadwal mingguan dari cadangan.',
                          )
                        : null,
                    value: repeat == PaydayRepeat.monthly,
                    onChanged: (val) => setModalState(
                      () => repeat =
                          val ? PaydayRepeat.monthly : PaydayRepeat.none,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () async {
                    final day = repeat == PaydayRepeat.monthly
                        ? parseDateParts(nextPayday).day
                        : null;
                    final weekday = repeat == PaydayRepeat.weekly
                        ? (schedule.paydayWeekday ?? getIsoWeekday(nextPayday))
                        : null;
                    await ref.read(repositoryProvider).updateSettings(
                          SettingsEntriesCompanion(
                            nextPayday: Value(nextPayday),
                            paydayRepeat: Value(repeat.name),
                            paydayDay: Value(day),
                            paydayWeekday: Value(weekday),
                          ),
                        );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      _showSettingsSnack(context, 'Jadwal kiriman diperbarui');
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _adjustBalance(BuildContext context, WidgetRef ref) async {
    final homeState = ref.read(homeStateProvider);
    final currentToday = ref.read(todayProvider);
    if (homeState == null) return;
    final ctrl = TextEditingController(
      text: homeState.currentBalance.toString(),
    );
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsed = parseNominalInput(ctrl.text);
          return AlertDialog(
            title: const Text('Koreksi saldo'),
            actionsOverflowButtonSpacing: 8,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Saldo tercatat saat ini: ${formatFull(homeState.currentBalance)}. Masukkan jumlah uang yang benar-benar ada.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  decoration: InputDecoration(
                    labelText: 'Saldo asli',
                    helperText: parsed != null
                        ? 'Terbaca: ${formatFull(parsed)}'
                        : null,
                    errorText: error,
                  ),
                  onChanged: (_) => setDialogState(() => error = null),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  final raw = ctrl.text.trim();
                  final isNeg = raw.startsWith('-') || raw.startsWith(minusSign);
                  final cleaned = isNeg ? raw.substring(1) : raw;
                  final mag = parseNominalInput(cleaned);
                  if (mag == null || mag > maxAmount) {
                    setDialogState(() => error = 'Nominal belum valid.');
                    return;
                  }
                  final target = isNeg ? -mag : mag;
                  await ref.read(repositoryProvider).addBalanceAdjustment(
                        currentBalance: homeState.currentBalance,
                        targetBalance: target,
                        date: currentToday,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    _showSettingsSnack(
                      context,
                      'Saldo disesuaikan ke ${formatFull(target)}',
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editThreshold(
    BuildContext context,
    WidgetRef ref,
    int currentThreshold,
  ) async {
    final ctrl = TextEditingController(text: currentThreshold.toString());
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsed = parseNominalInput(ctrl.text);
          return AlertDialog(
            title: const Text('Batas Mode Tanggal Tua'),
            actionsOverflowButtonSpacing: 8,
            content: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                labelText: 'Nominal batas harian',
                hintText: 'Contoh: 30rb',
                helperText: parsed != null
                    ? 'Terbaca: ${formatFull(parsed)}'
                    : null,
                errorText: error,
              ),
              onChanged: (_) => setDialogState(() => error = null),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  final amount = parseNominalInput(ctrl.text);
                  if (amount == null || amount < 1000 || amount > maxAmount) {
                    setDialogState(() => error = 'Minimal Rp 1.000.');
                    return;
                  }
                  await ref.read(repositoryProvider).updateSettings(
                        SettingsEntriesCompanion(
                          tanggalTuaThreshold: Value(amount),
                        ),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    _showSettingsSnack(
                      context,
                      'Batas Mode Tanggal Tua diperbarui',
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final data = ref.watch(
      settingsProvider.select((s) {
        final v = s.value;
        if (v == null) return null;
        return (
          nextPayday: v.nextPayday,
          repeat: v.paydayRepeat,
          paydayDay: v.paydayDay,
          paydayWeekday: v.paydayWeekday,
          threshold: v.tanggalTuaThreshold,
        );
      }),
    );
    if (data == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Keuangan & jadwal'),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.calendar_today_rounded,
                  color: colors.primary,
                ),
                title: const Text(
                  'Jadwal kiriman',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${formatWeekdayShortDate(data.nextPayday)} · ${_repeatLabel(data.repeat, data.nextPayday, data.paydayDay, data.paydayWeekday)}',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _editPayday(context, ref, (
                  nextPayday: data.nextPayday,
                  repeat: data.repeat,
                  paydayDay: data.paydayDay,
                  paydayWeekday: data.paydayWeekday,
                )),
              ),
              Divider(height: 1, color: colors.borderSoft),
              ListTile(
                leading: Icon(Icons.tune_rounded, color: colors.primary),
                title: const Text(
                  'Koreksi saldo',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Samakan saldo tercatat dengan uang di tangan',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _adjustBalance(context, ref),
              ),
              Divider(height: 1, color: colors.borderSoft),
              ListTile(
                leading: Icon(Icons.speed_rounded, color: colors.primary),
                title: const Text(
                  'Batas Mode Tanggal Tua',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(formatFull(data.threshold)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _editThreshold(context, ref, data.threshold),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TemplatesSection extends ConsumerWidget {
  const _TemplatesSection();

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
        (expenseCats.isNotEmpty ? expenseCats.first.id : 'cat-jajan');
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
                    existing == null ? 'Tambah template' : 'Ubah template',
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
                      hintText: 'Contoh: Kopi',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nominal',
                      hintText: 'Contoh: 12rb',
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
                    Text(error!, style: TextStyle(color: colors.warmInk)),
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
                      final repo = ref.read(repositoryProvider);
                      if (existing == null) {
                        await repo.addTemplate(
                          label: label,
                          amount: amount,
                          categoryId: catId,
                        );
                      } else {
                        await repo.updateTemplate(
                          existing.copyWith(
                            label: label,
                            amount: amount,
                            categoryId: catId,
                          ),
                        );
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Simpan'),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ref
                            .read(repositoryProvider)
                            .deleteTemplate(existing.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: colors.warmInk,
                      ),
                      label: Text(
                        'Hapus template',
                        style: TextStyle(color: colors.warmInk),
                      ),
                    ),
                  ],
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final templates = ref.watch(templatesProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: _SectionTitle('Template catat cepat')),
            TextButton.icon(
              onPressed: () => _editTemplate(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Card(
          child: templates.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada template.'),
                )
              : Column(
                  children: [
                    for (var i = 0; i < templates.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: colors.borderSoft),
                      ListTile(
                        leading: CategoryIconBadge(
                          category: catMap[templates[i].categoryId],
                          size: 38,
                        ),
                        title: Text(
                          templates[i].label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(formatFull(templates[i].amount)),
                        onTap: () => _editTemplate(context, ref, templates[i]),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Geser ke atas',
                              onPressed: i == 0
                                  ? null
                                  : () => _moveTemplate(ref, templates, i, -1),
                              icon: const Icon(Icons.keyboard_arrow_up_rounded),
                            ),
                            IconButton(
                              tooltip: 'Geser ke bawah',
                              onPressed: i == templates.length - 1
                                  ? null
                                  : () => _moveTemplate(ref, templates, i, 1),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

Future<ImportMode?> showImportModeDialog(BuildContext context) {
  return showDialog<ImportMode>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: const Text('Impor cadangan'),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Pilih cara memuat data. Gabungkan akan melewati ID yang sudah ada; Ganti semua akan menimpa seluruh data di perangkat.',
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(ImportMode.merge),
            child: const Text('Gabungkan'),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ImportMode.replace),
            child: const Text('Ganti semua'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
}

class _DataSection extends ConsumerStatefulWidget {
  const _DataSection();

  @override
  ConsumerState<_DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends ConsumerState<_DataSection> {
  bool _busy = false;

  Future<void> _exportFile({required bool isCsv}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final db = ref.read(databaseProvider);
      final today = ref.read(todayProvider);
      final content = isCsv ? await exportToCsv(db) : await exportToJson(db);
      final dir = await getTemporaryDirectory();
      final name = isCsv
          ? 'tanggal-tua-$today.csv'
          : 'tanggal-tua-backup-$today.json';
      final file = File(p.join(dir.path, name));
      await file.writeAsString(content, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: isCsv ? 'text/csv' : 'application/json',
              name: name,
            ),
          ],
          text: isCsv ? 'Ekspor CSV Tanggal Tua' : 'Cadangan JSON Tanggal Tua',
        ),
      );
    } catch (_) {
      if (mounted) _showSettingsSnack(context, 'Gagal menyiapkan berkas ekspor.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importJson() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih berkas cadangan JSON',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked == null) return;
      final raw = utf8.decode(await picked.readAsBytes());
      if (!mounted) return;

      final mode = await showImportModeDialog(context);
      if (mode == null) return;

      final db = ref.read(databaseProvider);
      final count = await importFromJson(db, raw, mode);
      if (mounted) {
        _showSettingsSnack(context, 'Berhasil mengimpor $count transaksi.');
      }
    } on FormatException catch (err) {
      if (mounted) _showSettingsSnack(context, err.message);
    } catch (_) {
      if (mounted) _showSettingsSnack(context, 'Gagal membaca berkas cadangan.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResetAll() async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus semua data?'),
        actionsOverflowButtonSpacing: 8,
        content: const Text(UiStrings.deleteAllConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi terakhir'),
        actionsOverflowButtonSpacing: 8,
        content: const Text(
          'Semua transaksi, template, dan pengaturan akan kembali seperti baru dipasang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.appColors.warm,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus permanen'),
          ),
        ],
      ),
    );
    if (step2 != true) return;

    await ref.read(repositoryProvider).resetAllData(ref.read(todayProvider));
    if (mounted) _showSettingsSnack(context, 'Semua data telah dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final lastExportAt = ref.watch(
      settingsProvider.select((s) => s.value?.lastExportAt),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Data & cadangan'),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.upload_file_rounded, color: colors.primary),
                title: const Text(
                  'Ekspor cadangan (JSON)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  lastExportAt != null
                      ? 'Terakhir: ${lastExportAt.split('T').first}'
                      : 'Belum pernah dicadangkan',
                ),
                onTap: _busy ? null : () => _exportFile(isCsv: false),
              ),
              Divider(height: 1, color: colors.borderSoft),
              ListTile(
                leading: Icon(
                  Icons.table_chart_outlined,
                  color: colors.primary,
                ),
                title: const Text(
                  'Ekspor CSV',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Buka di Excel atau Google Sheets'),
                onTap: _busy ? null : () => _exportFile(isCsv: true),
              ),
              Divider(height: 1, color: colors.borderSoft),
              ListTile(
                leading: Icon(Icons.download_rounded, color: colors.primary),
                title: const Text(
                  'Impor cadangan (JSON)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Dukung berkas backup versi web v1 & v2',
                ),
                onTap: _busy ? null : _importJson,
              ),
              Divider(height: 1, color: colors.borderSoft),
              ListTile(
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: colors.warmInk,
                ),
                title: Text(
                  'Hapus semua data',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colors.warmInk,
                  ),
                ),
                onTap: _confirmResetAll,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Tentang'),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  UiStrings.appName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  UiStrings.versionLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  UiStrings.privacySummary,
                  style: TextStyle(fontSize: 13, color: colors.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: context.appColors.muted,
      ),
    );
  }
}
