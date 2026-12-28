import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/allowance.dart';
import '../domain/dates.dart';
import '../domain/models.dart';
import '../domain/parser/keywords.dart';
import 'database.dart';

const int currentBackupSchemaVersion = 2;

const List<TemplateRecord> defaultTemplates = [
  TemplateRecord(
    id: 'tpl-kopi',
    label: 'Kopi',
    amount: 12000,
    categoryId: 'cat-jajan',
    order: 1,
    usageCount: 0,
  ),
  TemplateRecord(
    id: 'tpl-parkir',
    label: 'Parkir',
    amount: 2000,
    categoryId: 'cat-transport',
    order: 2,
    usageCount: 0,
  ),
  TemplateRecord(
    id: 'tpl-makan',
    label: 'Makan',
    amount: 15000,
    categoryId: 'cat-makan',
    order: 3,
    usageCount: 0,
  ),
];

AppSettings createDefaultSettings([String? currentToday]) {
  final effectiveToday = currentToday ?? todayDate();
  return AppSettings(
    id: 'main',
    schemaVersion: currentBackupSchemaVersion,
    hasOnboarded: false,
    openingBalance: 0,
    openingDate: effectiveToday,
    nextPayday: defaultNextPayday(effectiveToday),
    paydayRepeat: PaydayRepeat.monthly,
    paydayDay: 1,
    paydayWeekday: null,
    tanggalTuaThreshold: defaultTanggalTuaThreshold,
    theme: ThemePreference.system,
  );
}

CategoriesCompanion categoryToCompanion(CategoryRecord c) {
  return CategoriesCompanion.insert(
    id: c.id,
    kind: c.kind.name,
    name: c.name,
    icon: c.icon,
    tone: c.tone,
    keywordsJson: jsonEncode(c.keywords),
    sortOrder: c.order,
    isDefault: c.isDefault,
    isSystem: Value(c.isSystem),
  );
}

TemplatesCompanion templateToCompanion(TemplateRecord t) {
  return TemplatesCompanion.insert(
    id: t.id,
    label: t.label,
    amount: t.amount,
    categoryId: t.categoryId,
    sortOrder: t.order,
    usageCount: Value(t.usageCount),
  );
}

SettingsEntriesCompanion settingsToCompanion(AppSettings s) {
  return SettingsEntriesCompanion.insert(
    id: s.id,
    schemaVersion: Value(s.schemaVersion),
    hasOnboarded: Value(s.hasOnboarded),
    openingBalance: Value(s.openingBalance),
    openingDate: s.openingDate,
    nextPayday: s.nextPayday,
    paydayRepeat: Value(s.paydayRepeat.name),
    paydayDay: Value(s.paydayDay),
    paydayWeekday: Value(s.paydayWeekday),
    tanggalTuaThreshold: Value(s.tanggalTuaThreshold),
    theme: Value(s.theme.name),
    lastExportAt: Value(s.lastExportAt),
    reminderEnabled: Value(s.reminderEnabled),
    reminderTime: Value(s.reminderTime),
    lastCelebratedStreak: Value(s.lastCelebratedStreak),
    backupSnoozeUntil: Value(s.backupSnoozeUntil),
    iosHintDismissed: Value(s.iosHintDismissed),
  );
}

Future<void> ensureSeeded(AppDatabase db, {String? currentToday}) async {
  final effectiveToday = currentToday ?? todayDate();
  final quickCheck = await db.customSelect(
    '''
    SELECT
      (SELECT COUNT(*) FROM settings_entries WHERE id = 'main') AS has_settings,
      (SELECT COUNT(*) FROM categories) AS cat_count,
      (SELECT COUNT(*) FROM categories
       WHERE id IN ('cat-tabungan', 'cat-tarik-tabungan') AND is_system = 1) AS sys_count
    ''',
  ).getSingle();
  if (quickCheck.read<int>('has_settings') == 1 &&
      quickCheck.read<int>('cat_count') > 0 &&
      quickCheck.read<int>('sys_count') == systemCategories.length) {
    return;
  }

  await db.transaction(() async {
    final existingCategories = await db.select(db.categories).get();
    if (existingCategories.isEmpty) {
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          db.categories,
          allDefaultCategories.map(categoryToCompanion).toList(),
        );
      });
    } else {
      for (final sysCat in systemCategories) {
        final match = await (db.select(
          db.categories,
        )..where((t) => t.id.equals(sysCat.id))).getSingleOrNull();
        if (match == null) {
          await db.into(db.categories).insert(categoryToCompanion(sysCat));
        } else if (!match.isSystem) {
          await (db.update(db.categories)..where((t) => t.id.equals(sysCat.id)))
              .write(const CategoriesCompanion(isSystem: Value(true)));
        }
      }
    }

    final mainSettings = await (db.select(
      db.settingsEntries,
    )..where((t) => t.id.equals('main'))).getSingleOrNull();
    final existingTemplates = await db.select(db.templates).get();
    if (mainSettings == null && existingTemplates.isEmpty) {
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          db.templates,
          defaultTemplates.map(templateToCompanion).toList(),
        );
      });
    }

    if (mainSettings == null) {
      await db
          .into(db.settingsEntries)
          .insert(settingsToCompanion(createDefaultSettings(effectiveToday)));
    }
  });
}
