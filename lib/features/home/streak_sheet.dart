import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/dates.dart';
import '../../domain/streak.dart';
import '../../theme/app_theme.dart';
import '../transactions/post_save_effects.dart';

Future<void> showStreakSheet(
  BuildContext context, {
  required VoidCallback onRecordTransaction,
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
    builder: (_) => StreakSheet(onRecordTransaction: onRecordTransaction),
  );
}

class StreakSheet extends ConsumerWidget {
  const StreakSheet({super.key, required this.onRecordTransaction});

  final VoidCallback onRecordTransaction;

  String _statusDescription(StreakSummary streak) {
    if (streak.isLoggedToday) {
      return 'Hari ini sudah tercatat. Pertahankan ritmenya.';
    }
    if (streak.isPendingToday) {
      return 'Catat transaksi atau tandai hari ini tanpa pengeluaran agar streak tetap nyambung.';
    }
    if (streak.currentStreak == 0 && streak.longestStreak > 0) {
      return getBrokenStreakCopy(streak.longestStreak);
    }
    return 'Catat transaksi pertama atau tandai hari tanpa pengeluaran untuk mulai.';
  }

  Future<void> _handleMarkNoSpend(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
    final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);
    final today = ref.read(todayProvider);
    final lastCelebratedStreak =
        ref.read(settingsProvider).value?.lastCelebratedStreak ?? 0;
    final loggedTxDatesBefore =
        ref.read(loggedTransactionDatesProvider).value ??
        await repo.getLoggedTransactionDates();
    final dayMarksBefore =
        ref.read(dayMarksProvider).value ?? await repo.getAllDayMarks();

    await markNoSpendTodayWithEffects(
      repo: repo,
      toastNotifier: toastNotifier,
      mascotReaction: mascotReaction,
      mascotCelebration: mascotCelebration,
      loggedTxDatesBefore: loggedTxDatesBefore,
      dayMarksBefore: dayMarksBefore,
      lastCelebratedStreak: lastCelebratedStreak,
      today: today,
    );
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _handleRemoveNoSpend(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final toastNotifier = ref.read(toastProvider.notifier);
    final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);
    final today = ref.read(todayProvider);

    final removed = await repo.removeDayMark(today);
    mascotCelebration.clear();
    if (context.mounted) Navigator.of(context).pop();
    toastNotifier.show(
      message: 'Penanda hari tanpa pengeluaran dihapus',
      onUndo: () async {
        if (removed != null) {
          await repo.restoreDayMark(removed);
        } else {
          await repo.markNoSpendDay(today);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final streak = ref.watch(streakProvider);
    final today = ref.watch(todayProvider);
    final dayMarks = ref.watch(dayMarksProvider).value ?? const [];
    final hasTodayNoSpendMark = dayMarks.any(
      (m) => m.date == today && m.kind == 'no_spend',
    );
    final firstWeek = streak.last14Days.take(7).toList();
    final secondWeek = streak.last14Days.skip(7).take(7).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Streak Mencatat',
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
                    icon: Icon(Icons.close_rounded, size: 20, color: colors.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.coin,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.local_fire_department_rounded,
                      size: 24,
                      color: colors.coinInk,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${streak.currentStreak} hari berturut-turut',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            color: colors.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Streak terpanjang: ${streak.longestStreak} hari',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _statusDescription(streak),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.45,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '14 hari terakhir',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Aktivitas pencatatan 14 hari terakhir',
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    _DayDotRow(days: firstWeek),
                    const SizedBox(height: 10),
                    _DayDotRow(days: secondWeek),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Decision 1 (Opsi B): recording a transaction is the primary action.
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                onRecordTransaction();
              },
              child: const Text('Catat transaksi'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: ButtonStyle(
                minimumSize: const WidgetStatePropertyAll(
                  Size(double.infinity, 48),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? colors.bg
                      : colors.surface,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? colors.muted
                      : colors.ink,
                ),
                side: WidgetStateProperty.resolveWith(
                  (states) => BorderSide(
                    color: states.contains(WidgetState.disabled)
                        ? colors.border
                        : colors.borderControl,
                  ),
                ),
                textStyle: const WidgetStatePropertyAll(
                  TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              onPressed: streak.isLoggedToday
                  ? null
                  : () => _handleMarkNoSpend(context, ref),
              child: const Text('Hari ini tidak ada pengeluaran'),
            ),
            const SizedBox(height: 8),
            Text(
              streak.isLoggedToday
                  ? 'Hari ini sudah tercatat di streakmu.'
                  : 'Mencatat pengeluaran atau pemasukan sudah otomatis menyambung streak.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.35,
              ),
            ),
            if (hasTodayNoSpendMark) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  foregroundColor: colors.ink,
                  side: BorderSide(color: colors.borderControl),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => _handleRemoveNoSpend(context, ref),
                child: const Text('Batalkan penanda hari ini'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayDotRow extends StatelessWidget {
  const _DayDotRow({required this.days});

  final List<StreakDayPoint> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: Semantics(
              label:
                  '${formatShortDate(day.date)}: ${day.logged ? 'tercatat' : 'belum tercatat'}',
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: day.logged ? colors.primary : colors.surface,
                      border: Border.all(
                        color: day.logged || day.isToday
                            ? colors.primary
                            : colors.borderControl,
                        width: !day.logged && day.isToday ? 1.5 : 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    parseDateParts(day.date).day.toString(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: day.isToday
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: day.isToday ? colors.ink : colors.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
