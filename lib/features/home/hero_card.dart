import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/streak.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/progress_bar.dart';

BoxDecoration _heroDecoration(
  AppColors colors, {
  required bool isWarm,
  required bool isDark,
}) {
  final radius = BorderRadius.circular(28);
  if (isDark) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isWarm
            ? [colors.warm, colors.warmGradientEnd]
            : [colors.heroGradientStart, colors.heroGradientEnd],
      ),
      borderRadius: radius,
      border: Border.all(
        color: isWarm
            ? const Color(0x40F29B82)
            : (colors.heroBorder ?? colors.border),
      ),
    );
  }
  return BoxDecoration(
    color: isWarm ? colors.warm : colors.heroBg,
    borderRadius: radius,
  );
}

class HeroAmountText extends StatelessWidget {
  const HeroAmountText({
    super.key,
    required this.value,
    required this.color,
    this.fontSize = 52,
  });

  final String value;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      color: color,
      height: 1.08,
      letterSpacing: fontSize >= 52 ? -2.0 : -1.5,
    );

    final commaIndex = value.indexOf(',');
    final Widget text;
    if (commaIndex == -1 || commaIndex == 0) {
      text = Text(value, style: baseStyle, maxLines: 1, softWrap: false);
    } else {
      final before = value.substring(0, commaIndex - 1);
      final beforeCommaChar = value.substring(commaIndex - 1, commaIndex);
      final after = value.substring(commaIndex + 1);
      text = Text.rich(
        TextSpan(
          style: baseStyle,
          children: [
            if (before.isNotEmpty) TextSpan(text: before),
            TextSpan(
              text: beforeCommaChar,
              style: const TextStyle(letterSpacing: -4.0),
            ),
            const TextSpan(
              text: ',',
              style: TextStyle(letterSpacing: -4.0),
            ),
            if (after.isNotEmpty) TextSpan(text: after),
          ],
        ),
        maxLines: 1,
        softWrap: false,
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: text,
    );
  }
}

class _AnimatedHeroAmount extends StatefulWidget {
  const _AnimatedHeroAmount({
    required this.target,
    required this.color,
  });

  final int target;
  final Color color;

  @override
  State<_AnimatedHeroAmount> createState() => _AnimatedHeroAmountState();
}

class _AnimatedHeroAmountState extends State<_AnimatedHeroAmount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _startValue;
  late int _targetValue;
  late int _displayedValue;

  @override
  void initState() {
    super.initState();
    _startValue = widget.target;
    _targetValue = widget.target;
    _displayedValue = widget.target;
    _controller =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 380),
          )
          ..addListener(_onTick)
          ..addStatusListener(_onStatus);
  }

  void _onTick() {
    final t = _controller.value;
    final next = t >= 1.0
        ? _targetValue
        : (_startValue +
                  (_targetValue - _startValue) * Curves.easeOutCubic.transform(t))
              .round();
    if (next != _displayedValue && mounted) {
      setState(() => _displayedValue = next);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _displayedValue != _targetValue &&
        mounted) {
      setState(() => _displayedValue = _targetValue);
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedHeroAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.target == _targetValue) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _startValue = widget.target;
      _targetValue = widget.target;
      _displayedValue = widget.target;
      return;
    }
    _startValue = _displayedValue;
    _targetValue = widget.target;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.removeStatusListener(_onStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: HeroAmountText(
        value: formatHeroShort(_displayedValue),
        color: widget.color,
      ),
    );
  }
}

class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.state,
    required this.nextPayday,
    required this.today,
    required this.onRecordIncome,
    required this.onEditPayday,
    this.celebration,
    this.showPaydayBanner = false,
    this.onDismissPaydayBanner,
  });

  final HomeStateResult state;
  final String nextPayday;
  final String today;
  final VoidCallback onRecordIncome;
  final VoidCallback onEditPayday;
  final MascotCelebration? celebration;
  final bool showPaydayBanner;
  final VoidCallback? onDismissPaydayBanner;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWarm =
        state.state == HomeStateKind.tanggalTua ||
        state.state == HomeStateKind.over;
    final decoration = _heroDecoration(colors, isWarm: isWarm, isDark: isDark);
    final shortPayday = formatShortDate(nextPayday);
    final chipText = state.state == HomeStateKind.tanggalTua
        ? '$shortPayday · ${state.daysLeft} hari lagi'
        : 'Kiriman $shortPayday · ${state.daysLeft} hari lagi';
    final showCelebration = canShowMascotCelebration(
      celebration: celebration,
      homeState: state.state,
      today: today,
    );
    final displayMood = showCelebration ? celebration!.mood : state.mood;
    final mascotCopy = showCelebration
        ? celebration!.message
        : getMascotCopy(
            state: state.state,
            today: today,
            remainingToday: state.remainingToday,
          );

    final banner = showPaydayBanner
        ? Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _PaydayHeroBanner(
              onRecord: () {
                onDismissPaydayBanner?.call();
                onRecordIncome();
              },
              onDismiss: () => onDismissPaydayBanner?.call(),
            ),
          )
        : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?banner,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (state.state == HomeStateKind.tanggalTua)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.coin,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    UiStrings.heroBadgeTanggalTua,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: colors.coinInk,
                    ),
                  ),
                )
              else
                Text(
                  state.state == HomeStateKind.paydayNeeded
                      ? UiStrings.remainingBalanceLabel
                      : UiStrings.heroLabelNormal,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.heroInk,
                  ),
                ),
              if (state.state != HomeStateKind.paydayNeeded)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.heroChip,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    chipText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.heroInk,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (state.state == HomeStateKind.paydayNeeded)
            _PaydayNeededBody(
              currentBalance: state.currentBalance,
              onEditPayday: onEditPayday,
              onRecordIncome: onRecordIncome,
            )
          else if (state.state == HomeStateKind.broke)
            _BrokeBody(
              currentBalance: state.currentBalance,
              onRecordIncome: onRecordIncome,
            )
          else
            _AllowanceBody(state: state),
          const SizedBox(height: 12),
          _MascotBubble(
            homeState: state.state,
            mood: displayMood,
            text: mascotCopy,
            isCelebrating: showCelebration,
            today: today,
          ),
        ],
      ),
    );
  }
}

class _PaydayHeroBanner extends StatelessWidget {
  const _PaydayHeroBanner({
    required this.onRecord,
    required this.onDismiss,
  });

  final VoidCallback onRecord;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      decoration: BoxDecoration(
        color: colors.coin,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              UiStrings.paydayPrompt,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.coinInk,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: colors.coinInk,
              foregroundColor: colors.coin,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: onRecord,
            child: const Text('Catat'),
          ),
          const SizedBox(width: 2),
          Semantics(
            label: 'Tutup pengingat kiriman',
            button: true,
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colors.coinInk,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
              onPressed: onDismiss,
              child: const Text('Nanti'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaydayNeededBody extends StatelessWidget {
  const _PaydayNeededBody({
    required this.currentBalance,
    required this.onEditPayday,
    required this.onRecordIncome,
  });

  final int currentBalance;
  final VoidCallback onEditPayday;
  final VoidCallback onRecordIncome;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              '${UiStrings.remainingBalanceLabel} ${formatSpokenRupiah(currentBalance)}',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatFull(currentBalance),
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: colors.heroInk,
                height: 1.1,
                letterSpacing: -1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tanggal kiriman sudah tiba atau lewat. Atur tanggal berikutnya agar jatah harianmu terhitung lagi.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.heroInk.withValues(alpha: 0.95),
            height: 1.35,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.coin,
                foregroundColor: colors.coinInk,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: onEditPayday,
              child: const Text(UiStrings.setNextPaydayCta),
            ),
            TextButton(
              style: TextButton.styleFrom(
                backgroundColor: colors.heroChip,
                foregroundColor: colors.heroInk,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: onRecordIncome,
              child: const Text(UiStrings.recordIncomeCta),
            ),
          ],
        ),
      ],
    );
  }
}

class _BrokeBody extends StatelessWidget {
  const _BrokeBody({
    required this.currentBalance,
    required this.onRecordIncome,
  });

  final int currentBalance;
  final VoidCallback onRecordIncome;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroAmountText(value: 'Rp 0', color: colors.heroInk),
        const SizedBox(height: 4),
        _BalanceLine(currentBalance: currentBalance),
        const SizedBox(height: 12),
        HeroProgressBar(
          ratio: 1.0,
          trackColor: colors.heroTrack,
          fillColor: colors.coin,
          height: 10,
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.coin,
              foregroundColor: colors.coinInk,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              textStyle: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: onRecordIncome,
            child: const Text(UiStrings.recordIncomeCta),
          ),
        ),
      ],
    );
  }
}

class _AllowanceBody extends StatelessWidget {
  const _AllowanceBody({required this.state});

  final HomeStateResult state;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AnimatedHeroAmount(
          target: state.remainingToday,
          color: colors.heroInk,
        ),
        const SizedBox(height: 4),
        Text(
          'dari jatah ${formatHeroShort(state.dailyAllowance)} · terpakai ${formatHeroShort(state.spentToday)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: colors.heroInk.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: 2),
        _BalanceLine(currentBalance: state.currentBalance),
        const SizedBox(height: 12),
        HeroProgressBar(
          ratio: state.usedRatio,
          trackColor: colors.heroTrack,
          fillColor: colors.coin,
          height: 10,
        ),
      ],
    );
  }
}

class _BalanceLine extends StatelessWidget {
  const _BalanceLine({required this.currentBalance});

  final int currentBalance;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      label:
          '${UiStrings.remainingBalanceLabel} ${formatSpokenRupiah(currentBalance)}',
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            UiStrings.remainingBalanceLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.heroMuted,
            ),
          ),
          Text(
            formatFull(currentBalance),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: colors.heroInk,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MascotBubble extends StatefulWidget {
  const _MascotBubble({
    required this.homeState,
    required this.mood,
    required this.text,
    required this.isCelebrating,
    required this.today,
  });

  final HomeStateKind homeState;
  final MascotMood mood;
  final String text;
  final bool isCelebrating;
  final String today;

  @override
  State<_MascotBubble> createState() => _MascotBubbleState();
}

class _MascotBubbleState extends State<_MascotBubble> {
  Timer? _winkTimer;
  Timer? _copyTimer;
  String? _tapMessage;
  bool _showingWink = false;
  int _tapCount = 0;
  MascotReactionEvent _localReaction = const MascotReactionEvent();

  void _clearTapFeedback({bool notify = true}) {
    _winkTimer?.cancel();
    _winkTimer = null;
    _copyTimer?.cancel();
    _copyTimer = null;
    if (_tapMessage != null || _showingWink) {
      if (notify && mounted) {
        setState(() {
          _tapMessage = null;
          _showingWink = false;
        });
      } else {
        _tapMessage = null;
        _showingWink = false;
      }
    }
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    final nextText = getMascotTapCopy(
      state: widget.homeState,
      tapIndex: _tapCount,
      isCelebrating: widget.isCelebrating,
    );
    _tapCount += 1;

    _winkTimer?.cancel();
    _copyTimer?.cancel();

    // Decision 3 (Opsi A): tapping during milestone celebration replays burst and keeps cheer.
    final reactionKind = widget.isCelebrating
        ? MascotReactionKind.milestoneBurst
        : MascotReactionKind.tapHop;

    setState(() {
      _tapMessage = nextText;
      _showingWink = !widget.isCelebrating;
      _localReaction = MascotReactionEvent(
        tick: _localReaction.tick + 1,
        kind: reactionKind,
      );
    });

    if (!widget.isCelebrating) {
      _winkTimer = Timer(const Duration(milliseconds: 1200), () {
        _winkTimer = null;
        if (mounted) setState(() => _showingWink = false);
      });
    }

    _copyTimer = Timer(const Duration(milliseconds: 4500), () {
      _copyTimer = null;
      if (mounted) setState(() => _tapMessage = null);
    });
  }

  @override
  void didUpdateWidget(covariant _MascotBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.homeState != widget.homeState ||
        oldWidget.today != widget.today ||
        oldWidget.isCelebrating != widget.isCelebrating) {
      _clearTapFeedback(notify: false);
    }
  }

  @override
  void dispose() {
    _winkTimer?.cancel();
    _copyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final activeMood = _showingWink ? MascotMood.wink : widget.mood;
    final activeText = _tapMessage ?? widget.text;
    final radius = BorderRadius.circular(18);

    // Decision 2 (Opsi A): entire mascot bubble is tappable for thumb comfort.
    return Semantics(
      container: true,
      button: true,
      hint: 'Ketuk untuk menyapa maskot Receh',
      child: Material(
        color: colors.heroChip,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          splashFactory: MediaQuery.disableAnimationsOf(context)
              ? NoSplash.splashFactory
              : null,
          onTap: _handleTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                RecehMascot(
                  mood: activeMood,
                  size: 40,
                  reactToSaves: true,
                  enableIdleBehavior: true,
                  localReactionEvent: _localReaction,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    activeText,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.heroInk,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
