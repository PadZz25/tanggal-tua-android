import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/parser/parse_quick_add.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../transactions/post_save_effects.dart';

class QuickAddBar extends ConsumerStatefulWidget {
  const QuickAddBar({super.key});

  @override
  ConsumerState<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends ConsumerState<QuickAddBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _hintMessage;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd() async {
    final openingDate = ref.read(settingsProvider).value?.openingDate;
    final categories = ref.read(categoriesProvider).value ?? const [];
    final currentToday = ref.read(todayProvider);
    if (openingDate == null) return;

    final result = parseQuickAdd(
      _controller.text,
      today: currentToday,
      categories: categories,
      openingDate: openingDate,
    );

    switch (result) {
      case ParseFailure(:final hint):
        setState(() => _hintMessage = hint);
        _focusNode.requestFocus();
      case ParseSuccess():
        final toastNotifier = ref.read(toastProvider.notifier);
        final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
        final mascotCelebration = ref.read(mascotCelebrationProvider.notifier);
        final repo = ref.read(repositoryProvider);
        final lastCelebratedStreak =
            ref.read(settingsProvider).value?.lastCelebratedStreak ?? 0;
        final loggedTxDatesBefore =
            ref.read(loggedTransactionDatesProvider).value ??
            await repo.getLoggedTransactionDates();
        final dayMarksBefore =
            ref.read(dayMarksProvider).value ?? await repo.getAllDayMarks();
        final budgetSnapshot = await captureBudgetSnapshotBeforeSave(
          repo: repo,
          today: currentToday,
          cachedBudgets: ref.read(budgetsProvider).value,
          cachedGoalIds: safeLoadedGoalIds(ref.read(goalIdsProvider)),
        );
        final categoryNames = {
          for (final e in ref.read(categoryMapProvider).entries)
            e.key: e.value.name,
        };

        final created = await repo.addTransaction(
          type: result.type,
          amount: result.amount,
          categoryId: result.categoryId,
          note: result.note,
          date: result.date,
          source: TransactionSource.quick,
        );
        if (mounted) {
          _controller.clear();
          _focusNode.unfocus();
          if (_hintMessage != null) setState(() => _hintMessage = null);
        }
        await runNewTransactionEffects(
          repo: repo,
          toastNotifier: toastNotifier,
          mascotReaction: mascotReaction,
          mascotCelebration: mascotCelebration,
          createdTx: created,
          loggedTxDatesBefore: loggedTxDatesBefore,
          dayMarksBefore: dayMarksBefore,
          lastCelebratedStreak: lastCelebratedStreak,
          today: currentToday,
          baseMessage: formatSavedToastMessage(created),
          undoTx: () => repo.deleteTransaction(created.id),
          budgets: budgetSnapshot.budgets,
          budgetExpensesBefore: budgetSnapshot.expensesBefore,
          categoryNames: categoryNames,
          existingGoalIds: budgetSnapshot.existingGoalIds,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(quickAddFocusTickProvider, (prev, next) {
      if (prev != next && mounted) {
        _focusNode.requestFocus();
      }
    });
    final colors = context.appColors;
    final openingDate = ref.watch(
      settingsProvider.select((s) => s.value?.openingDate),
    );
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);
    final currentToday = ref.watch(todayProvider);

    return Container(
      color: colors.bg,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              if (_hintMessage != null ||
                  openingDate == null ||
                  value.text.trim().isEmpty) {
                return const SizedBox.shrink();
              }
              final parsed = parseQuickAdd(
                value.text,
                today: currentToday,
                categories: categories,
                openingDate: openingDate,
              );
              if (parsed is! ParseSuccess) {
                return const SizedBox.shrink();
              }
              final catName = catMap[parsed.categoryId]?.name ?? 'Lainnya';
              final amountText = parsed.type == TransactionType.income
                  ? '+${formatHeroShort(parsed.amount)}'
                  : formatHeroShort(parsed.amount);

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                        children: [
                          TextSpan(text: catName),
                          const TextSpan(text: ' · '),
                          TextSpan(
                            text: amountText,
                            style: TextStyle(
                              color: colors.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: _focusNode,
            builder: (context, child) {
              final focused = _focusNode.hasFocus;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: focused ? colors.primary : colors.borderControl,
                    width: focused ? 2 : 1,
                  ),
                ),
                child: child,
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        label: UiStrings.quickInputLabel,
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitQuickAdd(),
                          onChanged: (_) {
                            if (_hintMessage != null) {
                              setState(() => _hintMessage = null);
                            }
                          },
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.ink,
                          ),
                          decoration: InputDecoration(
                            hintText: UiStrings.quickInputPlaceholder,
                            hintStyle: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: colors.muted,
                            ),
                            isDense: true,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(44, 44),
                        ),
                        tooltip: 'Simpan catatan cepat',
                        onPressed: _submitQuickAdd,
                        icon: const Icon(
                          Icons.arrow_upward_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_hintMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Text(
                _hintMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.warmInk,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
