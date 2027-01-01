bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

enum TransactionType { expense, income, adjustment }

enum TransactionSource { quick, form, template, voice }

enum CategoryKind { expense, income }

enum PaydayRepeat { none, monthly, weekly }

enum ThemePreference { system, light, dark }

enum GoalStatus { active, completed, archived }

enum BudgetPeriod { week, month }

enum HomeStateKind { normal, fresh, tanggalTua, over, broke, paydayNeeded }

enum MascotMood { smile, flat, oops, sleepy, cheer, wink }

enum ParseErrorCode {
  empty,
  noAmount,
  multipleAmounts,
  outOfRange,
  invalidAmount,
  beforeOpeningDate,
}

class PaydaySchedule {
  const PaydaySchedule({
    required this.paydayRepeat,
    this.paydayDay,
    this.paydayWeekday,
  });

  final PaydayRepeat paydayRepeat;
  final int? paydayDay;
  final int? paydayWeekday;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaydaySchedule &&
          paydayRepeat == other.paydayRepeat &&
          paydayDay == other.paydayDay &&
          paydayWeekday == other.paydayWeekday;

  @override
  int get hashCode => Object.hash(paydayRepeat, paydayDay, paydayWeekday);
}

class TransactionRecord {
  const TransactionRecord({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    this.goalId,
    required this.note,
    required this.date,
    required this.occurredAt,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final TransactionType type;
  final int amount;
  final String? categoryId;
  final String? goalId;
  final String note;
  final String date;
  final String occurredAt;
  final TransactionSource source;
  final String createdAt;
  final String updatedAt;

  TransactionRecord copyWith({
    TransactionType? type,
    int? amount,
    String? categoryId,
    bool clearCategoryId = false,
    String? goalId,
    bool clearGoalId = false,
    String? note,
    String? date,
    String? occurredAt,
    TransactionSource? source,
    String? createdAt,
    String? updatedAt,
  }) {
    return TransactionRecord(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      goalId: clearGoalId ? null : (goalId ?? this.goalId),
      note: note ?? this.note,
      date: date ?? this.date,
      occurredAt: occurredAt ?? this.occurredAt,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionRecord &&
          id == other.id &&
          type == other.type &&
          amount == other.amount &&
          categoryId == other.categoryId &&
          goalId == other.goalId &&
          note == other.note &&
          date == other.date &&
          occurredAt == other.occurredAt &&
          source == other.source &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    type,
    amount,
    categoryId,
    goalId,
    note,
    date,
    occurredAt,
    source,
    createdAt,
    updatedAt,
  );
}

class CategoryRecord {
  const CategoryRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.icon,
    required this.tone,
    required this.keywords,
    required this.order,
    required this.isDefault,
    this.isSystem = false,
  });

  final String id;
  final CategoryKind kind;
  final String name;
  final String icon;
  final String tone;
  final List<String> keywords;
  final int order;
  final bool isDefault;
  final bool isSystem;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryRecord &&
          id == other.id &&
          kind == other.kind &&
          name == other.name &&
          icon == other.icon &&
          tone == other.tone &&
          _listEquals(keywords, other.keywords) &&
          order == other.order &&
          isDefault == other.isDefault &&
          isSystem == other.isSystem;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    name,
    icon,
    tone,
    Object.hashAll(keywords),
    order,
    isDefault,
    isSystem,
  );
}

class TemplateRecord {
  const TemplateRecord({
    required this.id,
    required this.label,
    required this.amount,
    required this.categoryId,
    required this.order,
    required this.usageCount,
  });

  final String id;
  final String label;
  final int amount;
  final String categoryId;
  final int order;
  final int usageCount;

  TemplateRecord copyWith({
    String? label,
    int? amount,
    String? categoryId,
    int? order,
    int? usageCount,
  }) {
    return TemplateRecord(
      id: id,
      label: label ?? this.label,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      order: order ?? this.order,
      usageCount: usageCount ?? this.usageCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TemplateRecord &&
          id == other.id &&
          label == other.label &&
          amount == other.amount &&
          categoryId == other.categoryId &&
          order == other.order &&
          usageCount == other.usageCount;

  @override
  int get hashCode =>
      Object.hash(id, label, amount, categoryId, order, usageCount);
}

class AppSettings {
  const AppSettings({
    this.id = 'main',
    this.schemaVersion = 2,
    required this.hasOnboarded,
    required this.openingBalance,
    required this.openingDate,
    required this.nextPayday,
    required this.paydayRepeat,
    this.paydayDay,
    this.paydayWeekday,
    required this.tanggalTuaThreshold,
    required this.theme,
    this.lastExportAt,
    this.reminderEnabled = false,
    this.reminderTime = '20:00',
    this.lastCelebratedStreak = 0,
    this.backupSnoozeUntil,
    this.iosHintDismissed = false,
  });

  final String id;
  final int schemaVersion;
  final bool hasOnboarded;
  final int openingBalance;
  final String openingDate;
  final String nextPayday;
  final PaydayRepeat paydayRepeat;
  final int? paydayDay;
  final int? paydayWeekday;
  final int tanggalTuaThreshold;
  final ThemePreference theme;
  final String? lastExportAt;
  final bool reminderEnabled;
  final String reminderTime;
  final int lastCelebratedStreak;
  final String? backupSnoozeUntil;
  final bool iosHintDismissed;

  PaydaySchedule get paydaySchedule => PaydaySchedule(
    paydayRepeat: paydayRepeat,
    paydayDay: paydayDay,
    paydayWeekday: paydayWeekday,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          id == other.id &&
          schemaVersion == other.schemaVersion &&
          hasOnboarded == other.hasOnboarded &&
          openingBalance == other.openingBalance &&
          openingDate == other.openingDate &&
          nextPayday == other.nextPayday &&
          paydayRepeat == other.paydayRepeat &&
          paydayDay == other.paydayDay &&
          paydayWeekday == other.paydayWeekday &&
          tanggalTuaThreshold == other.tanggalTuaThreshold &&
          theme == other.theme &&
          lastExportAt == other.lastExportAt &&
          reminderEnabled == other.reminderEnabled &&
          reminderTime == other.reminderTime &&
          lastCelebratedStreak == other.lastCelebratedStreak &&
          backupSnoozeUntil == other.backupSnoozeUntil &&
          iosHintDismissed == other.iosHintDismissed;

  @override
  int get hashCode => Object.hash(
    id,
    schemaVersion,
    hasOnboarded,
    openingBalance,
    openingDate,
    nextPayday,
    paydayRepeat,
    paydayDay,
    paydayWeekday,
    tanggalTuaThreshold,
    theme,
    lastExportAt,
    reminderEnabled,
    reminderTime,
    lastCelebratedStreak,
    backupSnoozeUntil,
    iosHintDismissed,
  );
}

class GoalRecord {
  const GoalRecord({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.startDate,
    required this.deadline,
    required this.status,
    required this.lastMilestone,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int targetAmount;
  final String startDate;
  final String deadline;
  final GoalStatus status;
  final int lastMilestone;
  final String createdAt;

  GoalRecord copyWith({
    String? id,
    String? name,
    int? targetAmount,
    String? startDate,
    String? deadline,
    GoalStatus? status,
    int? lastMilestone,
    String? createdAt,
  }) {
    return GoalRecord(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      startDate: startDate ?? this.startDate,
      deadline: deadline ?? this.deadline,
      status: status ?? this.status,
      lastMilestone: lastMilestone ?? this.lastMilestone,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GoalRecord &&
          id == other.id &&
          name == other.name &&
          targetAmount == other.targetAmount &&
          startDate == other.startDate &&
          deadline == other.deadline &&
          status == other.status &&
          lastMilestone == other.lastMilestone &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    targetAmount,
    startDate,
    deadline,
    status,
    lastMilestone,
    createdAt,
  );
}

class DayMarkRecord {
  const DayMarkRecord({
    required this.date,
    this.kind = 'no_spend',
    required this.createdAt,
  });

  final String date;
  final String kind;
  final String createdAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DayMarkRecord &&
          date == other.date &&
          kind == other.kind &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(date, kind, createdAt);
}

class BudgetRecord {
  const BudgetRecord({
    required this.categoryId,
    required this.period,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
  });

  final String categoryId;
  final BudgetPeriod period;
  final int amount;
  final String createdAt;
  final String updatedAt;

  BudgetRecord copyWith({
    String? categoryId,
    BudgetPeriod? period,
    int? amount,
    String? createdAt,
    String? updatedAt,
  }) {
    return BudgetRecord(
      categoryId: categoryId ?? this.categoryId,
      period: period ?? this.period,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BudgetRecord &&
          categoryId == other.categoryId &&
          period == other.period &&
          amount == other.amount &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      Object.hash(categoryId, period, amount, createdAt, updatedAt);
}

class AllowanceCalculation {
  const AllowanceCalculation({
    required this.dailyAllowance,
    required this.remainingToday,
    required this.usedRatio,
  });

  final int dailyAllowance;
  final int remainingToday;
  final double usedRatio;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AllowanceCalculation &&
          dailyAllowance == other.dailyAllowance &&
          remainingToday == other.remainingToday &&
          usedRatio == other.usedRatio;

  @override
  int get hashCode => Object.hash(dailyAllowance, remainingToday, usedRatio);
}

class HomeStateResult {
  const HomeStateResult({
    required this.state,
    required this.mood,
    required this.daysLeft,
    required this.currentBalance,
    required this.spentToday,
    required this.dailyAllowance,
    required this.remainingToday,
    required this.usedRatio,
  });

  final HomeStateKind state;
  final MascotMood mood;
  final int daysLeft;
  final int currentBalance;
  final int spentToday;
  final int dailyAllowance;
  final int remainingToday;
  final double usedRatio;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeStateResult &&
          state == other.state &&
          mood == other.mood &&
          daysLeft == other.daysLeft &&
          currentBalance == other.currentBalance &&
          spentToday == other.spentToday &&
          dailyAllowance == other.dailyAllowance &&
          remainingToday == other.remainingToday &&
          usedRatio == other.usedRatio;

  @override
  int get hashCode => Object.hash(
    state,
    mood,
    daysLeft,
    currentBalance,
    spentToday,
    dailyAllowance,
    remainingToday,
    usedRatio,
  );
}

class KeywordOverrideRecord {
  const KeywordOverrideRecord({
    required this.phrase,
    required this.type,
    required this.categoryId,
    required this.updatedAt,
  });

  final String phrase;
  final TransactionType type;
  final String categoryId;
  final String updatedAt;

  KeywordOverrideRecord copyWith({
    String? phrase,
    TransactionType? type,
    String? categoryId,
    String? updatedAt,
  }) {
    return KeywordOverrideRecord(
      phrase: phrase ?? this.phrase,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeywordOverrideRecord &&
          phrase == other.phrase &&
          type == other.type &&
          categoryId == other.categoryId &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(phrase, type, categoryId, updatedAt);
}

sealed class ParseResult {
  const ParseResult();
}

final class ParseSuccess extends ParseResult {
  const ParseSuccess({
    required this.type,
    required this.amount,
    required this.note,
    required this.categoryId,
    required this.date,
    this.phraseCandidate = '',
    this.hasUserNote = false,
  });

  final TransactionType type;
  final int amount;
  final String note;
  final String categoryId;
  final String date;
  final String phraseCandidate;
  final bool hasUserNote;
}

final class ParseFailure extends ParseResult {
  const ParseFailure({
    required this.error,
    required this.hint,
  });

  final ParseErrorCode error;
  final String hint;
}
