import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/dates.dart';
import '../../domain/goals.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/mascot.dart';
import 'goal_detail_screen.dart';
import 'goal_sheets.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  bool _showArchived = false;

  Future<void> _onCreateGoal() async {
    final created = await showGoalFormSheet(context);
    if (created == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GoalDetailScreen(goalId: created.id),
      ),
    );
  }

  void _openDetail(GoalRecord goal) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GoalDetailScreen(goalId: goal.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final goalsAsync = ref.watch(goalsProvider);
    final metricsMap = ref.watch(goalMetricsMapProvider);
    final goals = goalsAsync.value ?? const <GoalRecord>[];
    final activeGoals = sortActiveGoals(goals);
    final completedGoals = goals
        .where((g) => g.status == GoalStatus.completed)
        .toList();
    final archivedGoals = goals
        .where((g) => g.status == GoalStatus.archived)
        .toList();
    final canCreate = activeGoals.length < maxActiveGoals;

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale = MediaQuery.textScalerOf(
                        context,
                      ).scale(1.0);
                      final stackHeader =
                          constraints.maxWidth < 320 || textScale >= 1.25;
                      final titleRow = Row(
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
                              onPressed: () => Navigator.of(context).pop(),
                              icon: Icon(
                                Icons.arrow_back_rounded,
                                size: 20,
                                color: colors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Target tabungan',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: colors.ink,
                                  ),
                                ),
                                Text(
                                  '${activeGoals.length}/$maxActiveGoals aktif',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                      final ctaButton = _CreateGoalButton(
                        enabled: canCreate,
                        onPressed: _onCreateGoal,
                      );
                      if (stackHeader) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            titleRow,
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ctaButton,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: titleRow),
                          const SizedBox(width: 8),
                          ctaButton,
                        ],
                      );
                    },
                  ),
                ),
                Expanded(
                  child: goalsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Gagal memuat daftar target tabungan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colors.warmInk,
                          ),
                        ),
                      ),
                    ),
                    data: (_) {
                      if (goals.isEmpty) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 36,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: colors.border),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const RecehMascot(
                                  mood: MascotMood.smile,
                                  size: 52,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Belum ada target tabungan',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Sisihkan pelan-pelan untuk dana darurat atau barang incaran.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: colors.muted,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                  ),
                                  onPressed: _onCreateGoal,
                                  child: const Text('Buat target'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                        children: [
                          if (!canCreate) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colors.statusHampirBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                'Batas $maxActiveGoals target aktif tercapai. Selesaikan atau arsipkan salah satu untuk membuat baru.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.statusHampir,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          for (var i = 0; i < activeGoals.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            if (metricsMap[activeGoals[i].id] != null)
                              _GoalCard(
                                goal: activeGoals[i],
                                metrics: metricsMap[activeGoals[i].id]!,
                                onTap: () => _openDetail(activeGoals[i]),
                              ),
                          ],
                          if (completedGoals.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Text(
                              'Selesai',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: colors.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (var i = 0; i < completedGoals.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              if (metricsMap[completedGoals[i].id] != null)
                                _GoalCard(
                                  goal: completedGoals[i],
                                  metrics: metricsMap[completedGoals[i].id]!,
                                  onTap: () => _openDetail(completedGoals[i]),
                                ),
                            ],
                          ],
                          if (archivedGoals.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Semantics(
                                container: true,
                                button: true,
                                expanded: _showArchived,
                                label: _showArchived
                                    ? 'Sembunyikan arsip'
                                    : 'Lihat arsip (${archivedGoals.length})',
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(44, 44),
                                    foregroundColor: colors.muted,
                                    textStyle: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () => setState(
                                    () => _showArchived = !_showArchived,
                                  ),
                                  icon: Icon(
                                    _showArchived
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    size: 18,
                                  ),
                                  label: ExcludeSemantics(
                                    child: Text(
                                      _showArchived
                                          ? 'Sembunyikan arsip'
                                          : 'Lihat arsip (${archivedGoals.length})',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_showArchived) ...[
                              const SizedBox(height: 8),
                              for (
                                var i = 0;
                                i < archivedGoals.length;
                                i++
                              ) ...[
                                if (i > 0) const SizedBox(height: 10),
                                if (metricsMap[archivedGoals[i].id] != null)
                                  _GoalCard(
                                    goal: archivedGoals[i],
                                    metrics: metricsMap[archivedGoals[i].id]!,
                                    onTap: () => _openDetail(archivedGoals[i]),
                                  ),
                              ],
                            ],
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const AppToastOverlay(bottomOffset: 16),
        ],
      ),
    );
  }
}

class _CreateGoalButton extends StatelessWidget {
  const _CreateGoalButton({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: enabled ? colors.primary : colors.surface,
        foregroundColor: enabled ? colors.onPrimary : colors.muted,
        disabledBackgroundColor: colors.surface,
        disabledForegroundColor: colors.muted,
        side: enabled ? null : BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: enabled ? onPressed : null,
      icon: const Icon(Icons.add_rounded, size: 17),
      label: const Text('Buat target'),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.metrics,
    required this.onTap,
  });

  final GoalRecord goal;
  final GoalMetrics metrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fillFactor = (metrics.percent / 100).clamp(0.0, 1.0);
    final radius = BorderRadius.circular(24);
    final (badgeLabel, badgeFg, badgeBg) = switch (goal.status) {
      GoalStatus.completed => (
        'Selesai dibeli',
        colors.primary,
        colors.primaryTint,
      ),
      GoalStatus.archived => ('Diarsipkan', colors.muted, colors.borderSoft),
      GoalStatus.active =>
        metrics.isAchieved
            ? ('Tercapai', colors.primary, colors.primaryTint)
            : (metrics.isPastDeadline
                  ? ('Lewat tenggat', colors.warmInk, colors.statusHabisBg)
                  : ('${metrics.percent}%', colors.primary, colors.primaryTint)),
    };

    return Semantics(
      container: true,
      button: true,
      label:
          '${goal.name}, $badgeLabel, terkumpul ${formatFull(metrics.saved)} dari ${formatFull(goal.targetAmount)}. Ketuk untuk buka detail',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: goal.status == GoalStatus.archived
                              ? colors.borderSoft
                              : colors.primaryTint,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          goal.status == GoalStatus.completed
                              ? Icons.check_rounded
                              : Icons.flag_outlined,
                          size: 19,
                          color: goal.status == GoalStatus.archived
                              ? colors.muted
                              : colors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              goal.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              'Tenggat ${formatShortDate(goal.deadline)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: badgeFg,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 9,
                      child: ColoredBox(
                        color: colors.borderSoft,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: fillFactor,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: goal.status == GoalStatus.archived
                                    ? colors.muted
                                    : colors.primary,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      Text(
                        '${formatShort(metrics.saved, withPrefix: true)} / ${formatShort(goal.targetAmount, withPrefix: true)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: colors.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (goal.status == GoalStatus.active &&
                          !metrics.isAchieved &&
                          !metrics.isPastDeadline)
                        Text(
                          '${metrics.daysLeft} hari lagi',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.muted,
                          ),
                        ),
                    ],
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
