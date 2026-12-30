import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/budgets.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/goals.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/summary.dart';
import '../../theme/app_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/segmented_control.dart';
import '../budgets/budgets_screen.dart';
import '../goals/goal_detail_screen.dart';
import '../goals/goals_screen.dart';
import 'category_donut_chart.dart';
import 'daily_expense_chart.dart';
import 'insights_card.dart';

class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final period = ref.watch(summaryPeriodProvider);
    final currentToday = ref.watch(todayProvider);
    final catMap = ref.watch(categoryMapProvider);
    final dataAsync = ref.watch(summaryViewDataProvider);
    final fallbackRange = getPeriodRange(period.kind, period.anchorDate);

    return SafeArea(
      child: ListView(
        key: const PageStorageKey<String>('summary_list'),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
            UiStrings.summaryTitle,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 12),
          AppSegmentedControl<PeriodKind>(
            variant: AppSegmentedVariant.primary,
            segments: const [
              (value: PeriodKind.week, label: UiStrings.summaryPeriodWeek),
              (value: PeriodKind.month, label: UiStrings.summaryPeriodMonth),
            ],
            selected: period.kind,
            onChanged: (next) =>
                ref.read(summaryPeriodProvider.notifier).setKind(next),
          ),
          const SizedBox(height: 12),
          dataAsync.when(
            loading: () => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PeriodNavigator(
                  label: fallbackRange.label,
                  canPrev: false,
                  canNext: false,
                  onPrev: () {},
                  onNext: () {},
                ),
                const SizedBox(height: 48),
                const Center(child: CircularProgressIndicator()),
              ],
            ),
            error: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PeriodNavigator(
                  label: fallbackRange.label,
                  canPrev: false,
                  canNext: false,
                  onPrev: () {},
                  onNext: () {},
                ),
                const SizedBox(height: 32),
                Text(
                  'Gagal memuat ringkasan keuangan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.warmInk,
                  ),
                ),
              ],
            ),
            data: (data) {
              final s = data.currentSummary;
              final isEmpty = s.txCount == 0 && s.saved == 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PeriodNavigator(
                    label: data.range.label,
                    canPrev: data.canPrev,
                    canNext: data.canNext,
                    onPrev: () =>
                        ref.read(summaryPeriodProvider.notifier).shift(-1),
                    onNext: () =>
                        ref.read(summaryPeriodProvider.notifier).shift(1),
                  ),
                  const SizedBox(height: 16),
                  if (isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 40,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const RecehMascot(mood: MascotMood.smile, size: 52),
                          const SizedBox(height: 12),
                          Text(
                            UiStrings.emptySummary,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _SummaryNumbersCard(
                      summary: s,
                      comparisonText: data.comparison.text,
                    ),
                    const SizedBox(height: 16),
                    InsightsCard(insights: data.insights),
                    const SizedBox(height: 16),
                    CategoryDonutChart(
                      range: data.range,
                      totalExpense: s.totalExpense,
                      byCategory: s.byCategory,
                      categoryMap: catMap,
                      onSelectCategory: (catId) {
                        ref
                            .read(historyFilterProvider.notifier)
                            .setFilter(HistoryFilter.all);
                        ref.read(historyQueryFilterProvider.notifier).setFilter(
                          HistoryQueryFilter(
                            categoryId: catId,
                            startDate: data.range.start,
                            endDate: data.range.end,
                          ),
                        );
                        ref.read(activeTabProvider.notifier).setTab(1);
                      },
                    ),
                    const SizedBox(height: 16),
                    DailyExpenseChart(
                      kind: period.kind,
                      today: currentToday,
                      dailyTotals: s.dailyTotals,
                    ),
                  ],
                  const SizedBox(height: 16),
                  const _SummaryBudgetsCard(),
                  const SizedBox(height: 16),
                  const _SummaryGoalsCard(),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({
    required this.label,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: 'Periode sebelumnya',
              padding: EdgeInsets.zero,
              onPressed: canPrev ? onPrev : null,
              icon: Icon(
                Icons.chevron_left_rounded,
                size: 22,
                color: canPrev
                    ? colors.ink
                    : colors.ink.withValues(alpha: 0.35),
              ),
            ),
          ),
          Expanded(
            child: Text(
              label,
              key: const ValueKey('summary_period_label'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
            ),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: 'Periode berikutnya',
              padding: EdgeInsets.zero,
              onPressed: canNext ? onNext : null,
              icon: Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: canNext
                    ? colors.ink
                    : colors.ink.withValues(alpha: 0.35),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryNumbersCard extends StatelessWidget {
  const _SummaryNumbersCard({
    required this.summary,
    required this.comparisonText,
  });

  final PeriodSummary summary;
  final String? comparisonText;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final formattedNet = summary.net > 0
        ? '+${formatFull(summary.net)}'
        : formatFull(summary.net);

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
          Text(
            UiStrings.summaryTotalExpense,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatFull(summary.totalExpense),
              key: const ValueKey('summary_total_expense'),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                height: 1.15,
                color: colors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.borderSoft),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              // 2 columns on phone widths so million-rupiah figures stay readable.
              if (constraints.maxWidth >= 560) {
                return Row(
                  children: [
                    Expanded(
                      child: _MetricBlock(
                        label: UiStrings.summaryTotalIncome,
                        value: formatFull(summary.totalIncome),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricBlock(
                        label: UiStrings.summaryNet,
                        value: formattedNet,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricBlock(
                        label: UiStrings.summaryAvgPerDay,
                        value: formatFull(summary.avgPerDay),
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MetricBlock(
                          label: UiStrings.summaryTotalIncome,
                          value: formatFull(summary.totalIncome),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MetricBlock(
                          label: UiStrings.summaryNet,
                          value: formattedNet,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _MetricBlock(
                    label: UiStrings.summaryAvgPerDay,
                    value: formatFull(summary.avgPerDay),
                  ),
                ],
              );
            },
          ),
          if (summary.saved != 0) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: colors.borderSoft),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ditabung',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.muted,
                    ),
                  ),
                ),
                Text(
                  formatFull(summary.saved),
                  key: const ValueKey('summary_saved'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
          if (comparisonText != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                comparisonText!,
                key: const ValueKey('summary_comparison_text'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.ink,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: colors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryBudgetsCard extends ConsumerWidget {
  const _SummaryBudgetsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final evaluations = ref.watch(budgetEvaluationsProvider);
    final catMap = ref.watch(categoryMapProvider);
    final topBudgets = evaluations.take(3).toList();

    return Container(
      key: const ValueKey('summary_budgets_card'),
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
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 16,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Anggaran',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: colors.primary,
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BudgetsScreen(),
                  ),
                ),
                child: Text(
                  evaluations.isNotEmpty ? 'Lihat semua' : 'Atur anggaran',
                ),
              ),
            ],
          ),
          if (topBudgets.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Belum ada batas kategori. Atur supaya pengeluaran Jajan atau Makan lebih terpantau.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (var i = 0; i < topBudgets.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              () {
                final ev = topBudgets[i];
                final catName = catMap[ev.budget.categoryId]?.name ?? 'Kategori';
                final (barColor, iconData) = switch (ev.status) {
                  BudgetStatus.habis => (
                    colors.warmInk,
                    Icons.warning_amber_rounded,
                  ),
                  BudgetStatus.hampir => (
                    colors.statusHampir,
                    Icons.error_outline_rounded,
                  ),
                  BudgetStatus.aman => (
                    colors.primary,
                    Icons.check_circle_outline_rounded,
                  ),
                };
                final fillFactor = ev.ratio.clamp(0.0, 1.0);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(iconData, size: 14, color: barColor),
                            const SizedBox(width: 6),
                            Text(
                              catName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          ev.statusText,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: barColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 8,
                        child: ColoredBox(
                          color: colors.borderSoft,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: fillFactor,
                              heightFactor: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: barColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }(),
            ],
          ],
        ],
      ),
    );
  }
}

class _SummaryGoalsCard extends ConsumerWidget {
  const _SummaryGoalsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final goals = ref.watch(goalsProvider).value ?? const <GoalRecord>[];
    final activeGoals = sortActiveGoals(goals);
    final primary = ref.watch(primaryActiveGoalProvider);

    return Container(
      key: const ValueKey('summary_goals_card'),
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
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.flag_outlined,
                  size: 16,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Target tabungan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: colors.primary,
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GoalsScreen(),
                  ),
                ),
                child: Text(goals.isNotEmpty ? 'Kelola' : 'Atur target'),
              ),
            ],
          ),
          if (primary == null) ...[
            const SizedBox(height: 6),
            Text(
              goals.isEmpty
                  ? 'Belum ada target tabungan. Sisihkan pelan-pelan untuk tujuanmu.'
                  : 'Belum ada target aktif saat ini.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Semantics(
              container: true,
              button: true,
              label:
                  '${primary.goal.name}, ${primary.metrics.percent} persen, ${formatShort(primary.metrics.saved, withPrefix: true)} dari ${formatShort(primary.goal.targetAmount, withPrefix: true)}. Ketuk untuk buka detail',
              child: Material(
                color: colors.bg,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GoalDetailScreen(goalId: primary.goal.id),
                    ),
                  ),
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  primary.goal.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${primary.metrics.percent}%',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              height: 8,
                              child: ColoredBox(
                                color: colors.borderSoft,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: (primary.metrics.percent / 100)
                                        .clamp(0.0, 1.0),
                                    heightFactor: 1,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            runSpacing: 2,
                            children: [
                              Text(
                                '${formatShort(primary.metrics.saved, withPrefix: true)} / ${formatShort(primary.goal.targetAmount, withPrefix: true)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: colors.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                'Tenggat ${formatShortDate(primary.goal.deadline)}',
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
            ),
            if (activeGoals.length > 1) ...[
              const SizedBox(height: 8),
              Text(
                '+${activeGoals.length - 1} target aktif lain',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.muted,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
