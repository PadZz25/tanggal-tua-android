import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/budgets.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import 'budget_sheet.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final budgetsAsync = ref.watch(budgetsProvider);
    final evaluations = ref.watch(budgetEvaluationsProvider);
    final catMap = ref.watch(categoryMapProvider);
    final expenseCats = ref.watch(
      selectableCategoriesProvider(CategoryKind.expense),
    );
    final budgetedIds = (budgetsAsync.value ?? const [])
        .map((b) => b.categoryId)
        .toSet();
    final canAddBudget = expenseCats.any((c) => !budgetedIds.contains(c.id));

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
                                  'Anggaran',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: colors.ink,
                                  ),
                                ),
                                Text(
                                  'Batas santai per kategori periode berjalan',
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
                      final ctaButton = _AddBudgetButton(
                        enabled: canAddBudget,
                        onPressed: () => showBudgetSheet(context),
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
                  child: budgetsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Gagal memuat daftar anggaran.',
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
                      if (evaluations.isEmpty) {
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
                                  'Belum ada anggaran kategori',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: colors.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Tentukan batas mingguan atau bulanan untuk kategori seperti Jajan atau Makan.',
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
                                  onPressed: canAddBudget
                                      ? () => showBudgetSheet(context)
                                      : null,
                                  child: const Text('Atur anggaran'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                        itemCount: evaluations.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ev = evaluations[index];
                          final cat = catMap[ev.budget.categoryId];
                          return _BudgetCard(
                            evaluation: ev,
                            category: cat,
                            onTap: () => showBudgetSheet(
                              context,
                              existing: ev.budget,
                            ),
                          );
                        },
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

class _AddBudgetButton extends StatelessWidget {
  const _AddBudgetButton({required this.enabled, required this.onPressed});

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
      label: const Text('Atur anggaran'),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.evaluation,
    required this.category,
    required this.onTap,
  });

  final BudgetEvaluation evaluation;
  final CategoryRecord? category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final catName = category?.name ?? 'Kategori';
    final periodLabel = evaluation.budget.period == BudgetPeriod.week
        ? 'Mingguan'
        : 'Bulanan';

    final (statusLabel, fgColor, bgColor, iconData) = switch (evaluation.status) {
      BudgetStatus.aman => (
        'Aman',
        colors.primary,
        colors.primaryTint,
        Icons.check_circle_outline_rounded,
      ),
      BudgetStatus.hampir => (
        'Hampir habis',
        colors.statusHampir,
        colors.statusHampirBg,
        Icons.error_outline_rounded,
      ),
      BudgetStatus.habis => (
        'Lewat / Habis',
        colors.warmInk,
        colors.statusHabisBg,
        Icons.warning_amber_rounded,
      ),
    };

    final fillFactor = evaluation.ratio.clamp(0.0, 1.0);
    final radius = BorderRadius.circular(24);

    return Semantics(
      container: true,
      button: true,
      label:
          '$catName, $periodLabel, ${evaluation.statusText}, terpakai ${formatFull(evaluation.spent)}. Ketuk untuk ubah anggaran',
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
                      CategoryIconBadge(
                        category: category,
                        size: 38,
                        iconSize: 19,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              catName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              '$periodLabel · ${evaluation.range.label}',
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
                          color: bgColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(iconData, size: 13, color: fgColor),
                            const SizedBox(width: 4),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: fgColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                                color: fgColor,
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
                    runSpacing: 4,
                    children: [
                      Text(
                        evaluation.statusText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: fgColor,
                        ),
                      ),
                      Text(
                        'Terpakai ${formatFull(evaluation.spent)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (evaluation.perHariText != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      evaluation.perHariText!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
