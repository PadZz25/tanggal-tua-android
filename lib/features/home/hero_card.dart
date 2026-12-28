import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/progress_bar.dart';

BoxDecoration _heroDecoration(
  AppColors colors, {
  required bool isWarm,
  required bool isDark,
}) {
  if (isDark) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isWarm
            ? [colors.warm, colors.warmGradientEnd]
            : [colors.heroGradientStart, colors.heroGradientEnd],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isWarm
            ? const Color(0x40F29B82)
            : (colors.heroBorder ?? colors.border),
      ),
    );
  }
  return BoxDecoration(
    color: isWarm ? colors.warm : colors.heroBg,
    borderRadius: BorderRadius.circular(22),
  );
}

class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.state,
    required this.nextPayday,
    required this.today,
    required this.onRecordIncome,
    required this.onEditPayday,
  });

  final HomeStateResult state;
  final String nextPayday;
  final String today;
  final VoidCallback onRecordIncome;
  final VoidCallback onEditPayday;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWarm =
        state.state == HomeStateKind.tanggalTua ||
        state.state == HomeStateKind.over;
    final decoration = _heroDecoration(colors, isWarm: isWarm, isDark: isDark);
    final mascotCopy = getMascotCopy(
      state: state.state,
      today: today,
      remainingToday: state.remainingToday,
    );

    if (state.state == HomeStateKind.paydayNeeded) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: decoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Kiriman tiba',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.heroMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              formatFull(state.currentBalance),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: colors.heroInk,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Saldo saat ini',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.heroMuted,
              ),
            ),
            const SizedBox(height: 14),
            _MascotBubble(mood: state.mood, text: mascotCopy),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.coin,
                foregroundColor: colors.coinInk,
              ),
              onPressed: onRecordIncome,
              child: const Text(UiStrings.recordIncomeCta),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.heroInk,
                side: BorderSide(color: colors.heroMuted),
              ),
              onPressed: onEditPayday,
              child: const Text(UiStrings.setNextPaydayCta),
            ),
          ],
        ),
      );
    }

    final heroLabel = state.state == HomeStateKind.over
        ? 'Lewat jatah hari ini'
        : (state.state == HomeStateKind.broke
              ? 'Saldo habis'
              : UiStrings.heroLabelNormal);
    final headlineAmount = state.state == HomeStateKind.broke
        ? formatHeroShort(state.currentBalance)
        : formatHeroShort(state.remainingToday);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                heroLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.heroMuted,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.heroChip,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Kiriman ${formatShortDate(nextPayday)} · ${state.daysLeft} hari lagi',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.heroInk,
                  ),
                ),
              ),
            ],
          ),
          if (state.state == HomeStateKind.tanggalTua) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.heroChip,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  UiStrings.heroBadgeTanggalTua,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.heroInk,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          // Proportional figures avoid wide gaps before the comma decimal in hero totals.
          Text(
            headlineAmount,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: colors.heroInk,
              height: 1.05,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'dari jatah ${formatHeroShort(state.dailyAllowance)} · terpakai ${formatHeroShort(state.spentToday)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.heroMuted,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            label:
                '${UiStrings.remainingBalanceLabel} ${formatSpokenRupiah(state.currentBalance)}',
            excludeSemantics: true,
            child: Row(
              children: [
                Text(
                  UiStrings.remainingBalanceLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.heroMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatFull(state.currentBalance),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: colors.heroInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HeroProgressBar(
            ratio: state.usedRatio,
            trackColor: colors.heroTrack,
            fillColor: colors.coin,
          ),
          const SizedBox(height: 12),
          _MascotBubble(mood: state.mood, text: mascotCopy),
        ],
      ),
    );
  }
}

class _MascotBubble extends StatelessWidget {
  const _MascotBubble({required this.mood, required this.text});

  final MascotMood mood;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.heroChip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          RecehMascot(mood: mood, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.heroInk,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
