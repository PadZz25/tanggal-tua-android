import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/mascot.dart';
import 'settings_detail_pages.dart';

export 'settings_detail_pages.dart'
    show
        BalanceAndLimitSettingsPage,
        DataBackupSettingsPage,
        PaydaySettingsPage,
        ReminderSettingsPage,
        TemplatesSettingsPage,
        ThemeSettingsPage,
        showReplaceImportConfirmDialog;

String _paydayRepeatLabel(PaydayRepeat repeat) {
  switch (repeat) {
    case PaydayRepeat.monthly:
      return 'Tiap bulan';
    case PaydayRepeat.weekly:
      return 'Tiap minggu';
    case PaydayRepeat.none:
      return 'Tidak berulang';
  }
}

String _themeLabel(ThemePreference theme) {
  switch (theme) {
    case ThemePreference.system:
      return 'Sistem';
    case ThemePreference.light:
      return 'Terang';
    case ThemePreference.dark:
      return 'Gelap';
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _open(BuildContext context, Widget page) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(settingsProvider.select((s) => s.value != null));
    if (!ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final colors = context.appColors;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: ListView(
              key: const PageStorageKey<String>('settings_list'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Row(
                  children: [
                    if (canPop) ...[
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
                    ],
                    Expanded(
                      child: Text(
                        'Pengaturan',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const _MenuGroupLabel('Keuangan'),
                const SizedBox(height: 8),
                _FinanceMenuGroup(onOpen: _open),
                const SizedBox(height: 20),
                const _MenuGroupLabel('Aplikasi'),
                const SizedBox(height: 8),
                _AppMenuGroup(onOpen: _open),
                const SizedBox(height: 28),
                const _SettingsFooter(),
              ],
            ),
          ),
          const AppToastOverlay(bottomOffset: 16),
        ],
      ),
    );
  }
}

class _FinanceMenuGroup extends ConsumerWidget {
  const _FinanceMenuGroup({required this.onOpen});

  final void Function(BuildContext context, Widget page) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paydayRepeat =
        ref.watch(settingsProvider.select((s) => s.value?.paydayRepeat)) ??
        PaydayRepeat.none;
    final templateCount = ref.watch(
      templatesProvider.select((t) => t.value?.length ?? 0),
    );

    return _MenuCard(
      rows: [
        _MenuRowData(
          icon: Icons.calendar_today_outlined,
          title: 'Jadwal kiriman',
          value: _paydayRepeatLabel(paydayRepeat),
          onTap: () => onOpen(context, const PaydaySettingsPage()),
        ),
        _MenuRowData(
          icon: Icons.tune_rounded,
          title: 'Saldo & batas',
          onTap: () => onOpen(context, const BalanceAndLimitSettingsPage()),
        ),
        _MenuRowData(
          icon: Icons.bookmarks_outlined,
          title: 'Template cepat',
          value: templateCount == 0 ? 'Belum ada' : '$templateCount template',
          onTap: () => onOpen(context, const TemplatesSettingsPage()),
        ),
      ],
    );
  }
}

class _AppMenuGroup extends ConsumerWidget {
  const _AppMenuGroup({required this.onOpen});

  final void Function(BuildContext context, Widget page) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme =
        ref.watch(settingsProvider.select((s) => s.value?.theme)) ??
        ThemePreference.system;
    final reminder = ref.watch(
      settingsProvider.select((s) {
        final v = s.value;
        return (
          enabled: v?.reminderEnabled ?? false,
          time: v?.reminderTime ?? '20:00',
        );
      }),
    );
    final lastExportAt = ref.watch(
      settingsProvider.select((s) => s.value?.lastExportAt),
    );
    final currentToday = ref.watch(todayProvider);

    return _MenuCard(
      rows: [
        _MenuRowData(
          icon: Icons.palette_outlined,
          title: 'Tampilan',
          value: _themeLabel(theme),
          onTap: () => onOpen(context, const ThemeSettingsPage()),
        ),
        _MenuRowData(
          icon: Icons.notifications_none_rounded,
          title: 'Pengingat',
          value: reminder.enabled ? 'Aktif · ${reminder.time}' : 'Mati',
          onTap: () => onOpen(context, const ReminderSettingsPage()),
        ),
        _MenuRowData(
          icon: Icons.folder_outlined,
          title: 'Cadangan & data',
          value: formatRelativeBackupAge(lastExportAt, currentToday),
          onTap: () => onOpen(context, const DataBackupSettingsPage()),
        ),
      ],
    );
  }
}

class _MenuGroupLabel extends StatelessWidget {
  const _MenuGroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: context.appColors.muted,
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.rows});

  final List<_MenuRowData> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 54,
                color: colors.borderSoft,
              ),
            _SettingsMenuRow(data: rows[i]),
          ],
        ],
      ),
    );
  }
}

class _MenuRowData {
  const _MenuRowData({
    required this.icon,
    required this.title,
    this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;
}

class _SettingsMenuRow extends StatelessWidget {
  const _SettingsMenuRow({required this.data});

  final _MenuRowData data;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final semanticLabel = data.value != null
        ? '${data.title}, ${data.value}'
        : data.title;

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: data.onTap,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Icon(data.icon, size: 21, color: colors.muted),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            data.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                          if (data.value != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              data.value!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.muted,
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

class _SettingsFooter extends StatelessWidget {
  const _SettingsFooter();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          const RecehMascot(mood: MascotMood.smile, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${UiStrings.appName} · ${UiStrings.versionLabel}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Offline, hanya di perangkat ini.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
