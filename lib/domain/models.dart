enum TransactionType { expense, income, adjustment }

enum TransactionSource { quick, form, template, voice }

enum CategoryKind { expense, income }

enum PaydayRepeat { none, monthly, weekly }

enum ThemePreference { system, light, dark }

enum GoalStatus { active, completed, archived }

enum BudgetPeriod { week, month }

enum HomeStateKind { normal, fresh, tanggalTua, over, broke, paydayNeeded }

enum MascotMood { smile, flat, oops, sleepy }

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
  });

  final TransactionType type;
  final int amount;
  final String note;
  final String categoryId;
  final String date;
}

final class ParseFailure extends ParseResult {
  const ParseFailure({
    required this.error,
    required this.hint,
  });

  final ParseErrorCode error;
  final String hint;
}
