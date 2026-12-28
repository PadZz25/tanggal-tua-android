import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/allowance.dart';
import '../domain/dates.dart';
import '../domain/models.dart';
import 'database.dart';
import 'repositories.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<TanggalTuaRepository>((ref) {
  return TanggalTuaRepository(ref.watch(databaseProvider));
});

final todayProvider = NotifierProvider<TodayNotifier, String>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<String> {
  @override
  String build() => todayDate();

  void refresh() {
    final current = todayDate();
    if (state != current) {
      state = current;
    }
  }
}

final paydayRolledBannerProvider =
    NotifierProvider<PaydayRolledBannerNotifier, bool>(
      PaydayRolledBannerNotifier.new,
    );

class PaydayRolledBannerNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;
  void dismiss() => state = false;
}

final activeTabProvider = NotifierProvider<ActiveTabNotifier, int>(
  ActiveTabNotifier.new,
);

class ActiveTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) => state = index;
}

final settingsProvider = StreamProvider<AppSettings?>((ref) {
  return ref.watch(repositoryProvider).watchSettings();
});

final categoriesProvider = StreamProvider<List<CategoryRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllCategories();
});

final templatesProvider = StreamProvider<List<TemplateRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllTemplates();
});

final transactionsProvider = StreamProvider<List<TransactionRecord>>((ref) {
  return ref.watch(repositoryProvider).watchAllTransactions();
});

final homeStateProvider = Provider<HomeStateResult?>((ref) {
  final settings = ref.watch(settingsProvider).value;
  final transactions = ref.watch(transactionsProvider).value;
  final currentToday = ref.watch(todayProvider);
  if (settings == null || transactions == null) return null;

  final balances = computeBalances(
    openingBalance: settings.openingBalance,
    openingDate: settings.openingDate,
    today: currentToday,
    transactions: transactions,
  );
  return getHomeState(
    today: currentToday,
    nextPayday: settings.nextPayday,
    currentBalance: balances.currentBalance,
    spentToday: balances.spentToday,
    tanggalTuaThreshold: settings.tanggalTuaThreshold,
  );
});
