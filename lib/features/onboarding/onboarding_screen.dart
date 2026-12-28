import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../domain/allowance.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/segmented_control.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final _balanceController = TextEditingController();
  late String _nextPayday;
  bool _repeatMonthly = true;
  ThemePreference _theme = ThemePreference.system;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    _nextPayday = defaultNextPayday(today);
    final currentSettings = ref.read(settingsProvider).value;
    if (currentSettings != null) {
      _theme = currentSettings.theme;
    }
  }

  @override
  void dispose() {
    _balanceController.dispose();
    super.dispose();
  }

  int? get _parsedBalance => parseNominalInput(_balanceController.text);

  Future<void> _pickPayday() async {
    final currentToday = ref.read(todayProvider);
    final tomorrow = dateFromString(addDays(currentToday, 1));
    final initial = dateFromString(_nextPayday);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(tomorrow) ? tomorrow : initial,
      firstDate: tomorrow,
      lastDate: DateTime(tomorrow.year + 2, 12, 31),
      helpText: 'Pilih tanggal kiriman berikutnya',
    );
    if (picked != null && mounted) {
      setState(() => _nextPayday = toDateString(picked));
    }
  }

  void _nextStep() {
    if (_step == 0) {
      final balance = _parsedBalance;
      if (balance == null || balance < 0 || balance > maxAmount) {
        setState(() {
          _errorText = 'Masukkan saldo awal yang valid (contoh: 845rb).';
        });
        return;
      }
      setState(() {
        _errorText = null;
        _step = 1;
      });
      return;
    }
    if (_step == 1) {
      setState(() {
        _errorText = null;
        _step = 2;
      });
    }
  }

  Future<void> _finish() async {
    final balance = _parsedBalance ?? 0;
    final currentToday = ref.read(todayProvider);
    final paydayDay = _repeatMonthly ? parseDateParts(_nextPayday).day : null;
    setState(() => _saving = true);
    await ref.read(repositoryProvider).completeOnboarding(
          openingBalance: balance,
          openingDate: currentToday,
          nextPayday: _nextPayday,
          paydayRepeat:
              _repeatMonthly ? PaydayRepeat.monthly : PaydayRepeat.none,
          paydayDay: paydayDay,
          paydayWeekday: null,
          theme: _theme,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final currentToday = ref.watch(todayProvider);
    final balance = _parsedBalance ?? 0;
    final daysLeft = daysBetween(currentToday, _nextPayday);
    final preview = computeAllowance(
      currentBalance: balance,
      spentToday: 0,
      daysLeft: daysLeft,
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (_step > 0)
                    IconButton(
                      onPressed: () => setState(() => _step -= 1),
                      tooltip: 'Kembali',
                      icon: const Icon(Icons.arrow_back_rounded),
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Text(
                      'Langkah ${_step + 1} dari 3',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 8),
              HeroProgressBar(
                ratio: (_step + 1) / 3,
                trackColor: colors.borderSoft,
                fillColor: colors.primary,
                height: 6,
                semanticLabel: 'Langkah ${_step + 1} dari 3',
              ),
              const SizedBox(height: 28),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: RecehMascot(size: 64)),
                      const SizedBox(height: 20),
                      if (_step == 0) ...[
                        Text(
                          'Berapa uangmu sekarang?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Dipakai untuk menghitung jatah harianmu. Datamu hanya ada di perangkat ini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: colors.muted),
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _balanceController,
                          keyboardType: TextInputType.text,
                          autofocus: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _nextStep(),
                          decoration: InputDecoration(
                            labelText: 'Saldo saat ini',
                            hintText: 'Contoh: 845rb atau 845000',
                            helperText: _parsedBalance != null &&
                                    _parsedBalance! >= 0
                                ? 'Terbaca: ${formatFull(_parsedBalance!)}'
                                : null,
                          ),
                          onChanged: (_) => setState(() => _errorText = null),
                        ),
                        if (_errorText != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _errorText!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.warmInk,
                            ),
                          ),
                        ],
                      ] else if (_step == 1) ...[
                        Text(
                          'Kapan kiriman berikutnya?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sisa uang dibagi rata sampai tanggal ini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: colors.muted),
                        ),
                        const SizedBox(height: 24),
                        Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: Icon(
                              Icons.calendar_today_rounded,
                              color: colors.primary,
                            ),
                            title: Text(
                              formatWeekdayShortDate(_nextPayday),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                              ),
                            ),
                            subtitle: Text(
                              '$daysLeft hari lagi',
                              style: TextStyle(color: colors.muted),
                            ),
                            trailing: const Text('Ubah'),
                            onTap: _pickPayday,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: SwitchListTile(
                            title: Text(
                              'Ulangi tiap bulan',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                              ),
                            ),
                            subtitle: Text(
                              'Otomatis geser ke bulan berikutnya saat tanggalnya tiba.',
                              style: TextStyle(color: colors.muted),
                            ),
                            value: _repeatMonthly,
                            onChanged: (val) =>
                                setState(() => _repeatMonthly = val),
                          ),
                        ),
                      ] else ...[
                        Text(
                          'Pilih tampilan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bisa diganti kapan saja di Pengaturan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: colors.muted),
                        ),
                        const SizedBox(height: 24),
                        AppSegmentedControl<ThemePreference>(
                          segments: const [
                            (value: ThemePreference.system, label: 'Sistem'),
                            (value: ThemePreference.light, label: 'Terang'),
                            (value: ThemePreference.dark, label: 'Gelap'),
                          ],
                          selected: _theme,
                          onChanged: (next) async {
                            setState(() => _theme = next);
                            await ref.read(repositoryProvider).updateSettings(
                                  SettingsEntriesCompanion(
                                    theme: Value(next.name),
                                  ),
                                );
                          },
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: Theme.of(context).brightness ==
                                  Brightness.dark
                              ? BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      colors.heroGradientStart,
                                      colors.heroGradientEnd,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: colors.heroBorder ?? colors.border,
                                  ),
                                )
                              : BoxDecoration(
                                  color: colors.heroBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Jatah hari pertamamu',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colors.heroMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                formatHeroShort(preview.dailyAllowance),
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  color: colors.heroInk,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${formatFull(balance)} dibagi $daysLeft hari',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: colors.heroMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : (_step < 2 ? _nextStep : _finish),
                child: Text(
                  _step < 2
                      ? 'Lanjut'
                      : (_saving ? 'Menyiapkan...' : 'Mulai catat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
