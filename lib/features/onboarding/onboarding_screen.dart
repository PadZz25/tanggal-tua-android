import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../domain/allowance.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/payday_schedule_control.dart';
import '../home/hero_card.dart';

const _presetAmounts = <({String label, String value})>[
  (label: '300rb', value: '300rb'),
  (label: '500rb', value: '500rb'),
  (label: '850rb', value: '850rb'),
  (label: '1,5jt', value: '1,5jt'),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 1;
  final _balanceController = TextEditingController();
  late String _nextPayday;
  PaydayRepeat _paydayRepeat = PaydayRepeat.monthly;
  late int _paydayWeekday;
  ThemePreference _theme = ThemePreference.system;
  String? _balanceError;
  String? _dateError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    _nextPayday = defaultNextPayday(today);
    _paydayWeekday = getIsoWeekday(today);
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

  void _handleStep1Next() {
    final balance = _parsedBalance;
    if (balance == null || !isValidAmount(balance)) {
      setState(() {
        _balanceError =
            'Masukkan nominal antara Rp 1 sampai Rp 1.000.000.000 (mis. 850rb)';
      });
      return;
    }
    setState(() {
      _balanceError = null;
      _step = 2;
    });
  }

  void _handleRepeatChange(PaydayRepeat nextMode) {
    final today = ref.read(todayProvider);
    setState(() {
      _paydayRepeat = nextMode;
      _dateError = null;
      if (nextMode == PaydayRepeat.weekly) {
        _nextPayday = getNextWeeklyPayday(today, _paydayWeekday);
      } else if (daysBetween(today, _nextPayday) <= 0) {
        _nextPayday = defaultNextPayday(today);
      }
    });
  }

  void _handleWeekdayChange(int weekday) {
    final today = ref.read(todayProvider);
    setState(() {
      _paydayWeekday = weekday;
      _nextPayday = getNextWeeklyPayday(today, weekday);
      _dateError = null;
    });
  }

  void _handleStep2Next() {
    final today = ref.read(todayProvider);
    if (_paydayRepeat != PaydayRepeat.weekly &&
        daysBetween(today, _nextPayday) <= 0) {
      setState(() => _dateError = 'Pilih tanggal kiriman setelah hari ini');
      return;
    }
    setState(() {
      if (_paydayRepeat == PaydayRepeat.weekly) {
        _nextPayday = getNextWeeklyPayday(today, _paydayWeekday);
      }
      _dateError = null;
      _step = 3;
    });
  }

  Future<void> _selectTheme(ThemePreference next) async {
    setState(() => _theme = next);
    await ref.read(repositoryProvider).updateSettings(
      SettingsEntriesCompanion(theme: Value(next.name)),
    );
  }

  Future<void> _finish() async {
    final balance = _parsedBalance;
    if (balance == null || !isValidAmount(balance) || _saving) return;
    final today = ref.read(todayProvider);
    final finalPayday = _paydayRepeat == PaydayRepeat.weekly
        ? getNextWeeklyPayday(today, _paydayWeekday)
        : _nextPayday;
    final paydayDay = _paydayRepeat == PaydayRepeat.monthly
        ? parseDateParts(finalPayday).day
        : null;
    setState(() => _saving = true);
    await ref.read(repositoryProvider).completeOnboarding(
      openingBalance: balance,
      openingDate: today,
      nextPayday: finalPayday,
      paydayRepeat: _paydayRepeat,
      paydayDay: paydayDay,
      paydayWeekday: _paydayRepeat == PaydayRepeat.weekly
          ? _paydayWeekday
          : null,
      theme: _theme,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final today = ref.watch(todayProvider);
    final balance = _parsedBalance;
    final validBalance = balance != null && isValidAmount(balance)
        ? balance
        : 0;
    final effectivePayday = _paydayRepeat == PaydayRepeat.weekly
        ? getNextWeeklyPayday(today, _paydayWeekday)
        : _nextPayday;
    final daysLeft = daysBetween(today, effectivePayday).clamp(1, 36500);
    final preview = computeAllowance(
      currentBalance: validBalance,
      spentToday: 0,
      daysLeft: daysLeft,
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 40).clamp(0, double.infinity),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const RecehMascot(size: 32),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tanggal Tua',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ),
                          if (_step <= 3) _StepDots(currentStep: _step),
                        ],
                      ),
                      const SizedBox(height: 36),
                      if (_step == 1)
                        _Step1Balance(
                          controller: _balanceController,
                          parsedBalance: balance,
                          errorText: _balanceError,
                          onChanged: () {
                            setState(() {
                              if (_balanceError != null) _balanceError = null;
                            });
                          },
                          onPreset: (value) {
                            _balanceController.text = value;
                            setState(() => _balanceError = null);
                          },
                          onNext: _handleStep1Next,
                        )
                      else if (_step == 2)
                        _Step2Payday(
                          today: today,
                          paydayRepeat: _paydayRepeat,
                          paydayWeekday: _paydayWeekday,
                          nextPayday: _nextPayday,
                          dateError: _dateError,
                          onRepeatChange: _handleRepeatChange,
                          onWeekdayChange: _handleWeekdayChange,
                          onDateChange: (val) {
                            setState(() {
                              _nextPayday = val;
                              _dateError = null;
                            });
                          },
                          onBack: () => setState(() => _step = 1),
                          onNext: _handleStep2Next,
                        )
                      else if (_step == 3)
                        _Step3Theme(
                          selectedTheme: _theme,
                          onSelectTheme: _selectTheme,
                          onBack: () => setState(() => _step = 2),
                          onNext: () => setState(() => _step = 4),
                        )
                      else
                        _Step4Summary(
                          dailyAllowance: preview.dailyAllowance,
                          balance: validBalance,
                          daysLeft: daysLeft,
                          saving: _saving,
                          onEdit: () => setState(() => _step = 3),
                          onStart: _finish,
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Text(
                      'Datamu hanya tersimpan di perangkat ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: colors.muted,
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

class _StepDots extends StatelessWidget {
  const _StepDots({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      label: 'Langkah $currentStep dari 3',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 3; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Container(
              width: currentStep == i ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: currentStep == i
                    ? colors.primary
                    : (currentStep > i
                          ? colors.primary.withValues(alpha: 0.6)
                          : colors.borderControl.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Step1Balance extends StatelessWidget {
  const _Step1Balance({
    required this.controller,
    required this.parsedBalance,
    required this.errorText,
    required this.onChanged,
    required this.onPreset,
    required this.onNext,
  });

  final TextEditingController controller;
  final int? parsedBalance;
  final String? errorText;
  final VoidCallback onChanged;
  final ValueChanged<String> onPreset;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Langkah 1 dari 3',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Uang yang kamu pegang sekarang berapa?',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.5,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Gabungan uang tunai dan saldo e-wallet atau rekening yang siap dipakai sampai kiriman berikutnya.',
          style: TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        Text(
          'Saldo saat ini',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onNext(),
          onChanged: (_) => onChanged(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
          decoration: InputDecoration(
            hintText: 'Contoh: 850rb atau 850000',
            hintStyle: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.muted,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: colors.borderControl),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: colors.borderControl),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: colors.primary, width: 2),
            ),
          ),
        ),
        if (parsedBalance != null && isValidAmount(parsedBalance!)) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Terbaca: ${formatFull(parsedBalance!)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
        ],
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              errorText!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.warmInk,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          'Pilihan cepat:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in _presetAmounts)
              Material(
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: colors.borderControl),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => onPreset(preset.value),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          preset.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
            textStyle: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          onPressed: onNext,
          child: const Text('Lanjut'),
        ),
      ],
    );
  }
}

class _Step2Payday extends StatelessWidget {
  const _Step2Payday({
    required this.today,
    required this.paydayRepeat,
    required this.paydayWeekday,
    required this.nextPayday,
    required this.dateError,
    required this.onRepeatChange,
    required this.onWeekdayChange,
    required this.onDateChange,
    required this.onBack,
    required this.onNext,
  });

  final String today;
  final PaydayRepeat paydayRepeat;
  final int paydayWeekday;
  final String nextPayday;
  final String? dateError;
  final ValueChanged<PaydayRepeat> onRepeatChange;
  final ValueChanged<int> onWeekdayChange;
  final ValueChanged<String> onDateChange;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Langkah 2 dari 3',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Kiriman atau gajian berikutnya tanggal berapa?',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.5,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Kami membagi saldomu dengan jumlah hari sampai tanggal ini.',
          style: TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        PaydayScheduleControl(
          today: today,
          paydayRepeat: paydayRepeat,
          paydayWeekday: paydayWeekday,
          nextPayday: nextPayday,
          dateLabel: 'Tanggal kiriman berikutnya',
          dateError: dateError,
          onRepeatChange: onRepeatChange,
          onWeekdayChange: onWeekdayChange,
          onDateChange: onDateChange,
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 52),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: onBack,
              child: const Text('Kembali'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: onNext,
                child: const Text('Lanjut'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Step3Theme extends StatelessWidget {
  const _Step3Theme({
    required this.selectedTheme,
    required this.onSelectTheme,
    required this.onBack,
    required this.onNext,
  });

  final ThemePreference selectedTheme;
  final ValueChanged<ThemePreference> onSelectTheme;
  final VoidCallback onBack;
  final VoidCallback onNext;

  static const _options = [
    (
      value: ThemePreference.system,
      title: 'Ikuti Sistem',
      desc: 'Otomatis menyesuaikan mode terang atau gelap perangkatmu',
    ),
    (
      value: ThemePreference.light,
      title: 'Terang Hangat',
      desc: 'Latar kertas krem yang terang dan nyaman di siang hari',
    ),
    (
      value: ThemePreference.dark,
      title: 'Gelap Tenang',
      desc: 'Permukaan gelap hangat yang teduh di malam hari',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Langkah 3 dari 3 (Opsional)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Pilih tema tampilan',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.5,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Kamu selalu bisa mengubahnya nanti di menu Pengaturan.',
          style: TextStyle(fontSize: 14, color: colors.muted, height: 1.4),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < _options.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ThemeRadioCard(
            title: _options[i].title,
            description: _options[i].desc,
            selected: selectedTheme == _options[i].value,
            onTap: () => onSelectTheme(_options[i].value),
          ),
        ],
        const SizedBox(height: 28),
        Row(
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 52),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: onBack,
              child: const Text('Kembali'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: onNext,
                child: const Text('Lihat jatah harianku'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeRadioCard extends StatelessWidget {
  const _ThemeRadioCard({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(20);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.primaryTint : colors.surface,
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
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? colors.primary : colors.borderControl,
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: selected
                        ? Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.primary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          description,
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
            ),
          ),
        ),
      ),
    );
  }
}

class _Step4Summary extends StatelessWidget {
  const _Step4Summary({
    required this.dailyAllowance,
    required this.balance,
    required this.daysLeft,
    required this.saving,
    required this.onEdit,
    required this.onStart,
  });

  final int dailyAllowance;
  final int balance;
  final int daysLeft;
  final bool saving;
  final VoidCallback onEdit;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const RecehMascot(size: 64),
        const SizedBox(height: 16),
        Text(
          'Siap dimulai!',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Jatah harianmu: ${formatHeroShort(dailyAllowance)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            children: [
              Text(
                'Boleh jajan hari ini',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.onPrimary.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: 6),
              HeroAmountText(
                value: formatHeroShort(dailyAllowance),
                color: colors.onPrimary,
                fontSize: 48,
              ),
              const SizedBox(height: 8),
              Text(
                'Dari saldo ${formatFull(balance)} untuk $daysLeft hari ke depan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.onPrimary.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 52),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: onEdit,
              child: const Text('Ubah'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: saving ? null : onStart,
                child: Text(saving ? 'Menyiapkan...' : 'Mulai'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
