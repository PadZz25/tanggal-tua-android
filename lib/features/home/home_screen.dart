import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../domain/banners.dart';
import '../../domain/copy.dart';
import '../../domain/dates.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../domain/savings.dart';
import '../../services/backup_export_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/mascot.dart';
import '../budgets/budgets_screen.dart';
import '../goals/goal_detail_screen.dart';
import '../transactions/post_save_effects.dart';
import '../transactions/transaction_sheet.dart';
import 'hero_card.dart';
import 'quick_add_bar.dart';
import 'quick_chips.dart';
import 'streak_sheet.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(
      settingsProvider.select((s) => s.value != null),
    ) && ref.watch(homeStateProvider.select((h) => h != null));

    if (!ready) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: ListView(
              key: const PageStorageKey<String>('home_list'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: const [
                _HomeHeader(),
                SizedBox(height: 8),
                _HeroSection(),
                _HomeBannerSection(),
                SizedBox(height: 12),
                _QuickChipsSection(),
                SizedBox(height: 12),
                _TodayTransactionsSection(),
                _HomePrimaryGoalSection(),
              ],
            ),
          ),
        ),
        const QuickAddBar(),
      ],
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final mood =
        ref.watch(homeStateProvider.select((h) => h?.mood)) ?? MascotMood.smile;
    return Row(
      children: [
        RecehMascot(mood: mood, size: 32, reactToSaves: true),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            UiStrings.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _StreakPill(
          onTap: () => showStreakSheet(
            context,
            onRecordTransaction: () => showTransactionSheet(context),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          height: 44,
          child: IconButton.outlined(
            onPressed: () => showTransactionSheet(context),
            tooltip: 'Tambah transaksi lengkap',
            style: IconButton.styleFrom(
              side: BorderSide(color: colors.borderControl),
              backgroundColor: colors.surface,
              padding: EdgeInsets.zero,
            ),
            icon: Icon(Icons.add_rounded, size: 20, color: colors.ink),
          ),
        ),
      ],
    );
  }
}

class _StreakPill extends ConsumerWidget {
  const _StreakPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final currentStreak = ref.watch(
      streakProvider.select((s) => s.currentStreak),
    );
    return Semantics(
      container: true,
      button: true,
      label: 'Streak mencatat $currentStreak hari',
      child: Material(
        color: colors.surface,
        shape: StadiumBorder(side: BorderSide(color: colors.borderControl)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$currentStreak hari',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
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

class _HeroSection extends ConsumerWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Decision 3c (Opsi A): clear celebration permanently when entering urgent states.
    ref.listen<HomeStateKind?>(
      homeStateProvider.select((h) => h?.state),
      (_, next) {
        if (next == HomeStateKind.over ||
            next == HomeStateKind.broke ||
            next == HomeStateKind.paydayNeeded) {
          ref.read(mascotCelebrationProvider.notifier).clear();
        }
      },
    );
    final homeState = ref.watch(homeStateProvider);
    final celebration = ref.watch(mascotCelebrationProvider);
    final nextPayday = ref.watch(
      settingsProvider.select((s) => s.value?.nextPayday),
    );
    final showPaydayBanner = ref.watch(
      activeHomeBannerProvider.select((b) => b == HomeBannerKind.payday),
    );
    final currentToday = ref.watch(todayProvider);
    if (homeState == null || nextPayday == null) return const SizedBox.shrink();

    return HeroCard(
      state: homeState,
      celebration: celebration,
      nextPayday: nextPayday,
      today: currentToday,
      showPaydayBanner: showPaydayBanner,
      onDismissPaydayBanner: () =>
          ref.read(paydayRolledBannerProvider.notifier).dismiss(),
      onRecordIncome: () => showTransactionSheet(
        context,
        initialType: TransactionType.income,
      ),
      onEditPayday: () => ref.read(activeTabProvider.notifier).setTab(3),
    );
  }
}

class _HomeBannerSection extends ConsumerWidget {
  const _HomeBannerSection();

  Future<void> _markNoSpend(WidgetRef ref) async {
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
  }

  Future<void> _exportBackup(WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final repo = ref.read(repositoryProvider);
    final today = ref.read(todayProvider);
    final shareFiles = ref.read(shareFilesProvider);
    final toast = ref.read(toastProvider.notifier);
    final outcome = await ref.read(jsonBackupExporterProvider)(
      db: db,
      repo: repo,
      today: today,
      shareFiles: shareFiles,
    );
    switch (outcome) {
      case BackupExportOutcome.shared:
        toast.show(message: 'Cadangan JSON berhasil dibagikan');
      case BackupExportOutcome.dismissed:
        toast.show(message: 'Ekspor dibatalkan');
      case BackupExportOutcome.failed:
        toast.show(message: 'Gagal menyiapkan cadangan JSON.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeBanner = ref.watch(activeHomeBannerProvider);
    if (activeBanner == null || activeBanner == HomeBannerKind.payday) {
      return const SizedBox.shrink();
    }

    final colors = context.appColors;

    if (activeBanner == HomeBannerKind.reminder) {
      final today = ref.watch(todayProvider);
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          key: const ValueKey('home_reminder_banner'),
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Belum catat hari ini?',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: 'Tutup pengingat hari ini',
                      padding: EdgeInsets.zero,
                      onPressed: () => ref
                          .read(dismissedReminderDateProvider.notifier)
                          .dismissForToday(today),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () => ref
                          .read(quickAddFocusTickProvider.notifier)
                          .requestFocus(),
                      child: const Text('Catat'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: colors.bg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _markNoSpend(ref),
                      child: const Text('Tidak ada pengeluaran'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (activeBanner == HomeBannerKind.backup) {
      final today = ref.watch(todayProvider);
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          key: const ValueKey('home_backup_banner'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.download_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sudah 30 hari belum ekspor cadangan.',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: () => _exportBackup(ref),
                    child: const Text('Ekspor'),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      backgroundColor: colors.bg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => ref
                        .read(repositoryProvider)
                        .updateSettings(
                          SettingsEntriesCompanion(
                            backupSnoozeUntil: Value(addDays(today, 7)),
                          ),
                        ),
                    child: const Text('Nanti'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final alert = ref.watch(budgetHomeAlertProvider);
    if (alert == null) return const SizedBox.shrink();

    final bgColor = alert.hasHabis
        ? colors.statusHabisBg
        : colors.statusHampirBg;
    final fgColor = alert.hasHabis ? colors.warmInk : colors.statusHampir;
    final radius = BorderRadius.circular(16);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        container: true,
        button: true,
        label: '${alert.text}. Ketuk untuk membuka Anggaran',
        child: Material(
          color: bgColor,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BudgetsScreen()),
            ),
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: fgColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          alert.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: fgColor,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickChipsSection extends ConsumerWidget {
  const _QuickChipsSection();

  Future<void> _tapTemplate(
    BuildContext context,
    WidgetRef ref,
    TemplateRecord tpl,
  ) async {
    final currentToday = ref.read(todayProvider);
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

    final result = await repo.applyTemplateQuickTap(
      templateId: tpl.id,
      date: currentToday,
    );
    await runNewTransactionEffects(
      repo: repo,
      toastNotifier: toastNotifier,
      mascotReaction: mascotReaction,
      mascotCelebration: mascotCelebration,
      createdTx: result.transaction,
      loggedTxDatesBefore: loggedTxDatesBefore,
      dayMarksBefore: dayMarksBefore,
      lastCelebratedStreak: lastCelebratedStreak,
      today: currentToday,
      baseMessage: 'Tersimpan · ${tpl.label} ${formatShort(-tpl.amount)}',
      undoTx: () => repo.revertTemplateQuickTap(
        templateId: tpl.id,
        transactionId: result.transaction.id,
        previousUsageCount: result.previousUsageCount,
      ),
      budgets: budgetSnapshot.budgets,
      budgetExpensesBefore: budgetSnapshot.expensesBefore,
      categoryNames: categoryNames,
      existingGoalIds: budgetSnapshot.existingGoalIds,
    );
  }

  Future<void> _openAddTemplateSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final expenseCats = ref.read(
      selectableCategoriesProvider(CategoryKind.expense),
    );
    final labelCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var selectedCatId = expenseCats.isNotEmpty
        ? expenseCats.first.id
        : 'cat-jajan';
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetAnimationStyleFor(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final colors = ctx.appColors;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 4,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tambah template catat cepat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: labelCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Nama',
                      hintText: 'Contoh: Es teh',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nominal',
                      hintText: 'Contoh: 5rb',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: expenseCats
                        .map(
                          (cat) => CategoryChip(
                            label: cat.name,
                            selected: cat.id == selectedCatId,
                            onTap: () =>
                                setModalState(() => selectedCatId = cat.id),
                          ),
                        )
                        .toList(),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.warmInk,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      final label = labelCtrl.text.trim();
                      final amount = parseNominalInput(amountCtrl.text);
                      if (label.isEmpty ||
                          amount == null ||
                          !isValidAmount(amount)) {
                        setModalState(
                          () => error = 'Isi nama dan nominal yang valid.',
                        );
                        return;
                      }
                      await ref.read(repositoryProvider).addTemplate(
                            label: label,
                            amount: amount,
                            categoryId: selectedCatId,
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Simpan template'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topTemplates = ref.watch(topTemplatesProvider);
    return QuickChips(
      topTemplates: topTemplates,
      onTapTemplate: (tpl) => _tapTemplate(context, ref, tpl),
      onAddTemplate: () => _openAddTemplateSheet(context, ref),
    );
  }
}

class _TodayTransactionsSection extends ConsumerWidget {
  const _TodayTransactionsSection();

  String _formatTimeHHMM(String isoString) {
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh.$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final todayTxs = ref.watch(todayTopTransactionsProvider).value ?? const [];
    final catMap = ref.watch(categoryMapProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                UiStrings.todaySectionTitle,
                style: TextStyle(
                  fontSize: 16,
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
              onPressed: () => ref.read(activeTabProvider.notifier).setTab(1),
              child: const Text(UiStrings.seeAllLink),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          padding: todayTxs.isEmpty
              ? const EdgeInsets.symmetric(horizontal: 20, vertical: 20)
              : const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.border),
          ),
          child: todayTxs.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RecehMascot(mood: MascotMood.smile, size: 40),
                    const SizedBox(height: 8),
                    Text(
                      UiStrings.emptyToday,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.muted,
                        height: 1.35,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < todayTxs.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSoft,
                        ),
                      _TodayTransactionRow(
                        tx: todayTxs[i],
                        category: todayTxs[i].categoryId != null
                            ? catMap[todayTxs[i].categoryId]
                            : null,
                        timeLabel: _formatTimeHHMM(todayTxs[i].occurredAt),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _TodayTransactionRow extends ConsumerWidget {
  const _TodayTransactionRow({
    required this.tx,
    required this.category,
    required this.timeLabel,
  });

  final TransactionRecord tx;
  final CategoryRecord? category;
  final String timeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final isAdj = tx.type == TransactionType.adjustment;
    final isPositive =
        tx.type == TransactionType.income || (isAdj && tx.amount > 0);
    final absAmount = tx.amount.abs();
    final amountLabel = isPositive
        ? '+${formatShort(absAmount)}'
        : formatShort(-absAmount);
    final categoryLabel = isAdj ? 'Koreksi saldo' : (category?.name ?? 'Lainnya');
    final subtitle = timeLabel.isNotEmpty
        ? '$categoryLabel · $timeLabel'
        : categoryLabel;
    final loadedGoalIds = safeLoadedGoalIds(ref.watch(goalIdsProvider));
    final isGoalLinked = isLinkedGoalTransaction(tx, loadedGoalIds);
    final goalId = tx.goalId;
    final canOpenGoal =
        goalId != null &&
        loadedGoalIds != null &&
        loadedGoalIds.contains(goalId);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: isGoalLinked
          ? () => ref.read(toastProvider.notifier).show(
              message: UiStrings.savingsLockedMessage,
              undoLabel: canOpenGoal ? 'Buka' : UiStrings.undoButton,
              onUndo: canOpenGoal
                  ? () {
                      if (context.mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GoalDetailScreen(goalId: goalId),
                          ),
                        );
                      }
                    }
                  : null,
            )
          : () => showTransactionSheet(context, existing: tx),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              CategoryIconBadge(
                category: category,
                isAdjustment: isAdj,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tx.note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        if (isGoalLinked) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Tabungan',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                amountLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isPositive ? colors.primary : colors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomePrimaryGoalSection extends ConsumerWidget {
  const _HomePrimaryGoalSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = ref.watch(primaryActiveGoalProvider);
    if (primary == null) return const SizedBox.shrink();

    final colors = context.appColors;
    final goal = primary.goal;
    final metrics = primary.metrics;
    final fillFactor = (metrics.percent / 100).clamp(0.0, 1.0);
    final radius = BorderRadius.circular(24);
    final progressLabel =
        '${formatShort(metrics.saved, withPrefix: true)} / ${formatShort(goal.targetAmount, withPrefix: true)}';

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        container: true,
        button: true,
        label:
            'Target ${goal.name}, ${metrics.percent} persen, $progressLabel. Ketuk untuk buka detail',
        child: Material(
          key: const ValueKey('home_primary_goal_card'),
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GoalDetailScreen(goalId: goal.id),
              ),
            ),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.primaryTint,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.flag_outlined,
                            size: 17,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Target · ${goal.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: colors.ink,
                                ),
                              ),
                              Text(
                                '$progressLabel · ${formatShortDate(goal.deadline)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colors.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${metrics.percent}%',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: colors.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
                                  color: colors.primary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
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
