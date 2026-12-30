import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/dates.dart';
import '../../domain/goals.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/savings.dart';
import '../../domain/streak.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import 'goal_sheets.dart';

enum _GoalMenuAction { complete, edit, archive, delete }

class GoalDetailScreen extends ConsumerStatefulWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  ConsumerState<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends ConsumerState<GoalDetailScreen> {
  bool _statusExpanded = false;
  bool _suggestionExpanded = false;

  Future<void> _onDeposit(GoalRecord goal, GoalMetrics metrics) async {
    final res = await showGoalDepositSheet(
      context,
      goal: goal,
      metrics: metrics,
    );
    if (res == null || !mounted) return;

    final today = ref.read(todayProvider);
    final toast = ref.read(toastProvider.notifier);
    final reaction = ref.read(mascotReactionTickProvider.notifier);
    final celebration = ref.read(mascotCelebrationProvider.notifier);
    final shortAmt = formatShort(res.amount, withPrefix: true);

    if (res.milestoneReached != null) {
      toast.show(
        message: 'Disisihkan $shortAmt ke ${goal.name}\nTarget capai ${res.milestoneReached}%',
      );
      celebration.show(
        MascotCelebration(
          mood: MascotMood.cheer,
          message: 'Target ${goal.name} capai ${res.milestoneReached}%!',
          date: today,
        ),
      );
      reaction.triggerMilestone();
    } else {
      toast.show(message: 'Disisihkan $shortAmt ke ${goal.name}');
      reaction.trigger(MascotReactionKind.saveNod);
    }
  }

  Future<void> _onWithdraw(GoalRecord goal, GoalMetrics metrics) async {
    final amount = await showGoalWithdrawSheet(
      context,
      goal: goal,
      metrics: metrics,
    );
    if (amount == null || !mounted) return;
    ref
        .read(toastProvider.notifier)
        .show(
          message:
              'Ditarik ${formatShort(amount, withPrefix: true)} dari ${goal.name}',
        );
  }

  Future<void> _onEdit(GoalRecord goal) async {
    final updated = await showGoalFormSheet(context, existing: goal);
    if (updated == null || !mounted) return;
    ref.read(toastProvider.notifier).show(message: 'Target diperbarui');
  }

  Future<void> _onComplete(GoalRecord goal, int saved) async {
    final confirmed = await showCompleteGoalConfirmSheet(
      context,
      goal: goal,
      saved: saved,
    );
    if (!confirmed || !mounted) return;
    await ref.read(repositoryProvider).completeGoalWithPurchase(goal.id);
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ref
        .read(toastProvider.notifier)
        .show(message: '"${goal.name}" selesai dibeli');
  }

  Future<void> _onHideCompleted(GoalRecord goal) async {
    await ref.read(repositoryProvider).hideCompletedGoal(goal.id);
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ref
        .read(toastProvider.notifier)
        .show(message: 'Target dipindahkan ke arsip');
  }

  Future<void> _onArchive(GoalRecord goal, int saved) async {
    final confirmed = await showArchiveGoalConfirmSheet(
      context,
      goal: goal,
      saved: saved,
    );
    if (!confirmed || !mounted) return;
    final today = ref.read(todayProvider);
    final res = await ref
        .read(repositoryProvider)
        .archiveGoal(goalId: goal.id, today: today);
    HapticFeedback.lightImpact();
    if (!mounted) return;
    final msg = res.refundedAmount > 0
        ? 'Diarsipkan · ${formatShort(res.refundedAmount, withPrefix: true)} kembali ke saldo'
        : 'Target diarsipkan';
    ref.read(toastProvider.notifier).show(message: msg);
  }

  Future<void> _onDeletePermanently(
    GoalRecord goal,
    List<TransactionRecord> goalTxs,
    int saved,
  ) async {
    final confirmed = await showDeleteGoalConfirmSheet(
      context,
      goal: goal,
      txCount: goalTxs.length,
      saved: saved,
    );
    if (!confirmed || !mounted) return;

    final repo = ref.read(repositoryProvider);
    final toast = ref.read(toastProvider.notifier);
    final snapshot = await repo.deleteGoalPermanently(goal.id);
    HapticFeedback.lightImpact();
    if (!mounted) return;
    Navigator.of(context).pop();
    toast.show(
      message: 'Target "${goal.name}" dihapus',
      onUndo: () => repo.restoreDeletedGoalSnapshot(snapshot),
    );
  }

  Future<void> _onDeleteTx(
    GoalRecord goal,
    List<TransactionRecord> goalTxs,
    TransactionRecord tx,
  ) async {
    final toast = ref.read(toastProvider.notifier);
    if (!canDeleteGoalTransaction(goalTxs, goal.id, tx.id)) {
      toast.show(
        message: 'Tidak bisa dihapus karena tabungan jadi minus',
      );
      return;
    }

    final confirmed = await showDeleteGoalTxConfirmSheet(context, tx: tx);
    if (!confirmed || !mounted) return;
    final repo = ref.read(repositoryProvider);
    final deleted = await repo.deleteGoalTransaction(
      goalId: goal.id,
      txId: tx.id,
    );
    if (deleted == null || !mounted) return;
    HapticFeedback.lightImpact();
    toast.show(
      message: 'Riwayat dihapus',
      onUndo: () => repo.restoreTransaction(deleted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final goalsAsync = ref.watch(goalsProvider);
    final metricsMap = ref.watch(goalMetricsMapProvider);
    final allGoalTxs = ref.watch(goalTransactionsProvider).value ?? const [];
    final today = ref.watch(todayProvider);

    final goals = goalsAsync.value;
    final goal = goals?.where((g) => g.id == widget.goalId).firstOrNull;
    final metrics = goal != null ? metricsMap[goal.id] : null;
    final goalTxs = goal != null
        ? allGoalTxs.where((t) => t.goalId == goal.id).toList()
        : const <TransactionRecord>[];

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: goalsAsync.isLoading && goal == null
                ? const Center(child: CircularProgressIndicator())
                : (goal == null || metrics == null)
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Target tidak ditemukan.',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Kembali'),
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DetailHeader(
                        goal: goal,
                        metrics: metrics,
                        onBack: () => Navigator.of(context).pop(),
                        onMenuSelected: (action) => switch (action) {
                          _GoalMenuAction.complete => _onComplete(
                            goal,
                            metrics.saved,
                          ),
                          _GoalMenuAction.edit => _onEdit(goal),
                          _GoalMenuAction.archive => _onArchive(
                            goal,
                            metrics.saved,
                          ),
                          _GoalMenuAction.delete => _onDeletePermanently(
                            goal,
                            goalTxs,
                            metrics.saved,
                          ),
                        },
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          children: [
                            _ProgressCard(
                              goal: goal,
                              metrics: metrics,
                              statusExpanded: _statusExpanded,
                              onToggleStatus: () => setState(
                                () => _statusExpanded = !_statusExpanded,
                              ),
                              onEditDeadline: () => _onEdit(goal),
                            ),
                            if (goal.status == GoalStatus.active &&
                                !metrics.isAchieved &&
                                !metrics.isPastDeadline &&
                                metrics.perWeek != null &&
                                metrics.perMonth != null) ...[
                              const SizedBox(height: 12),
                              _SuggestionCard(
                                metrics: metrics,
                                expanded: _suggestionExpanded,
                                onToggle: () => setState(
                                  () => _suggestionExpanded =
                                      !_suggestionExpanded,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            if (goal.status == GoalStatus.active)
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(44, 48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _onDeposit(goal, metrics),
                                      icon: const Icon(
                                        Icons.savings_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Sisihkan'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(44, 48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                      ),
                                      onPressed: metrics.saved > 0
                                          ? () => _onWithdraw(goal, metrics)
                                          : null,
                                      icon: const Icon(
                                        Icons.north_east_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Tarik'),
                                    ),
                                  ),
                                ],
                              )
                            else if (goal.status == GoalStatus.completed)
                              _StatusActionCard(
                                message: 'Target selesai dibeli. Riwayat tersimpan.',
                                buttonLabel: 'Sembunyikan',
                                isDestructive: false,
                                onPressed: () => _onHideCompleted(goal),
                              )
                            else
                              _StatusActionCard(
                                message: 'Target diarsipkan.',
                                buttonLabel: 'Hapus permanen',
                                isDestructive: true,
                                onPressed: () => _onDeletePermanently(
                                  goal,
                                  goalTxs,
                                  metrics.saved,
                                ),
                              ),
                            const SizedBox(height: 20),
                            Text(
                              'Riwayat setoran & penarikan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (goalTxs.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 24,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Text(
                                  'Belum ada setoran atau penarikan.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: colors.muted,
                                  ),
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < goalTxs.length; i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          color: colors.borderSoft,
                                        ),
                                      _GoalTxRow(
                                        tx: goalTxs[i],
                                        today: today,
                                        canDelete:
                                            goal.status == GoalStatus.active,
                                        onDelete: () => _onDeleteTx(
                                          goal,
                                          goalTxs,
                                          goalTxs[i],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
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

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.goal,
    required this.metrics,
    required this.onBack,
    required this.onMenuSelected,
  });

  final GoalRecord goal;
  final GoalMetrics metrics;
  final VoidCallback onBack;
  final ValueChanged<_GoalMenuAction> onMenuSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final badge = switch (goal.status) {
      GoalStatus.completed => (
        label: 'Selesai dibeli',
        fg: colors.primary,
        bg: colors.primaryTint,
      ),
      GoalStatus.archived => (
        label: 'Diarsipkan',
        fg: colors.muted,
        bg: colors.borderSoft,
      ),
      GoalStatus.active =>
        metrics.isAchieved
            ? (
                label: 'Tercapai',
                fg: colors.primary,
                bg: colors.primaryTint,
              )
            : null,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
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
              onPressed: onBack,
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
                  goal.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: colors.ink,
                    height: 1.15,
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badge.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: badge.fg,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (goal.status == GoalStatus.active) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: PopupMenuButton<_GoalMenuAction>(
                  tooltip: 'Menu target',
                  padding: EdgeInsets.zero,
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: colors.border),
                  ),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: colors.ink,
                  ),
                  onSelected: onMenuSelected,
                  itemBuilder: (_) => [
                    PopupMenuItem<_GoalMenuAction>(
                      value: _GoalMenuAction.complete,
                      enabled: metrics.saved > 0,
                      child: Row(
                        children: [
                          Icon(
                            Icons.shopping_bag_outlined,
                            size: 18,
                            color: metrics.saved > 0
                                ? colors.ink
                                : colors.muted,
                          ),
                          const SizedBox(width: 10),
                          const Flexible(child: Text('Pakai untuk beli')),
                        ],
                      ),
                    ),
                    PopupMenuItem<_GoalMenuAction>(
                      value: _GoalMenuAction.edit,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: colors.ink,
                          ),
                          const SizedBox(width: 10),
                          const Flexible(child: Text('Ubah')),
                        ],
                      ),
                    ),
                    PopupMenuItem<_GoalMenuAction>(
                      value: _GoalMenuAction.archive,
                      child: Row(
                        children: [
                          Icon(
                            Icons.archive_outlined,
                            size: 18,
                            color: colors.ink,
                          ),
                          const SizedBox(width: 10),
                          const Flexible(child: Text('Arsipkan')),
                        ],
                      ),
                    ),
                    PopupMenuItem<_GoalMenuAction>(
                      value: _GoalMenuAction.delete,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: colors.warmInk,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Hapus',
                              style: TextStyle(
                                color: colors.warmInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.goal,
    required this.metrics,
    required this.statusExpanded,
    required this.onToggleStatus,
    required this.onEditDeadline,
  });

  final GoalRecord goal;
  final GoalMetrics metrics;
  final bool statusExpanded;
  final VoidCallback onToggleStatus;
  final VoidCallback onEditDeadline;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fillFactor = (metrics.percent / 100).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatFull(metrics.saved),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: colors.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${metrics.percent}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: ColoredBox(
                color: colors.borderSoft,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fillFactor,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'Target ${formatFull(goal.targetAmount)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: colors.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Tenggat ${formatShortDate(goal.deadline)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.muted,
                ),
              ),
            ],
          ),
          if (goal.status == GoalStatus.active) ...[
            const SizedBox(height: 12),
            if (metrics.isAchieved)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Target tercapai! Pakai lewat menu titik tiga.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                    height: 1.3,
                  ),
                ),
              )
            else if (metrics.isPastDeadline)
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  color: colors.statusHabisBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: colors.warmInk,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Lewat tenggat. Ubah tanggal?',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: colors.warmInk,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: colors.warmInk,
                        textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: onEditDeadline,
                      child: const Text('Ubah'),
                    ),
                  ],
                ),
              )
            else
              _ExpandableStatusStrip(
                metrics: metrics,
                expanded: statusExpanded,
                onToggle: onToggleStatus,
              ),
          ],
        ],
      ),
    );
  }
}

class _ExpandableStatusStrip extends StatelessWidget {
  const _ExpandableStatusStrip({
    required this.metrics,
    required this.expanded,
    required this.onToggle,
  });

  final GoalMetrics metrics;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (fg, bg, icon) = switch (metrics.trackStatus) {
      GoalTrackStatus.ahead => (
        colors.primary,
        colors.primaryTint,
        Icons.trending_up_rounded,
      ),
      GoalTrackStatus.onTrack => (
        colors.primary,
        colors.primaryTint,
        Icons.check_circle_outline_rounded,
      ),
      GoalTrackStatus.behind => (
        colors.statusHampir,
        colors.statusHampirBg,
        Icons.schedule_rounded,
      ),
    };
    final summaryLine =
        'Kurang ${formatShort(metrics.remaining, withPrefix: true)} · ${metrics.daysLeft} hari lagi';

    return Semantics(
      container: true,
      button: true,
      expanded: expanded,
      label:
          '${metrics.trackStatus.label}, $summaryLine. Ketuk untuk ${expanded ? 'tutup' : 'lihat'} rincian',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onToggle,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 15, color: fg),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            metrics.trackStatus.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                        ),
                        Icon(
                          expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: fg,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summaryLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (expanded) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Acuan hari ini: ${formatFull(metrics.expectedSaved)}.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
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

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.metrics,
    required this.expanded,
    required this.onToggle,
  });

  final GoalMetrics metrics;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final perWeek = metrics.perWeek!;
    final perMonth = metrics.perMonth!;
    final summaryLine =
        '${formatShort(perWeek, withPrefix: true)}/minggu · ${formatShort(perMonth, withPrefix: true)}/bulan';
    final radius = BorderRadius.circular(20);

    return Semantics(
      container: true,
      button: true,
      expanded: expanded,
      label:
          'Saran setoran, $summaryLine. Ketuk untuk ${expanded ? 'tutup' : 'lihat'} rincian',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onToggle,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Saran setoran',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                ),
                              ),
                              if (metrics.isHeavy) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.statusHampirBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Agak berat',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: colors.statusHampir,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: colors.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summaryLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (expanded) ...[
                      const SizedBox(height: 8),
                      Divider(height: 1, color: colors.borderSoft),
                      const SizedBox(height: 8),
                      Text(
                        'Per minggu: ${formatFull(perWeek)} (${metrics.weeksLeft} minggu)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Per bulan: ${formatFull(perMonth)} (${metrics.monthsLeft} bulan)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (metrics.dailyEffect != null &&
                          metrics.dailyEffect! > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Kurangi jatah harian sekitar ${formatFull(metrics.dailyEffect!)}/hari.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.muted,
                          ),
                        ),
                      ],
                      if (metrics.isHeavy) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.statusHampirBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Cukup berat (>50% jatah harian). Pertimbangkan ubah tenggat.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.statusHampir,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ],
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

class _StatusActionCard extends StatelessWidget {
  const _StatusActionCard({
    required this.message,
    required this.buttonLabel,
    required this.isDestructive,
    required this.onPressed,
  });

  final String message;
  final String buttonLabel;
  final bool isDestructive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: isDestructive ? colors.warmInk : colors.ink,
                side: BorderSide(
                  color: isDestructive ? colors.warmInk : colors.borderControl,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: onPressed,
              child: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalTxRow extends StatelessWidget {
  const _GoalTxRow({
    required this.tx,
    required this.today,
    required this.canDelete,
    required this.onDelete,
  });

  final TransactionRecord tx;
  final String today;
  final bool canDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDeposit = tx.type == TransactionType.expense;
    final label = isDeposit ? 'Sisihkan' : 'Tarik';
    final amountLabel = isDeposit
        ? '+${formatShort(tx.amount, withPrefix: true)}'
        : formatShort(-tx.amount, withPrefix: true);
    final dateLabel = formatHistoryDayHeader(tx.date, today);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDeposit ? colors.primaryTint : colors.borderSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isDeposit ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 18,
              color: isDeposit ? colors.primary : colors.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
                Text(
                  dateLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amountLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDeposit ? colors.primary : colors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (canDelete)
            SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                tooltip: 'Hapus riwayat ${tx.note}',
                padding: EdgeInsets.zero,
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: colors.muted,
                ),
              ),
            )
          else
            const SizedBox(width: 10),
        ],
      ),
    );
  }
}
