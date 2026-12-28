import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';

void main() {
  test('domain models compare by value for Riverpod select', () {
    const scheduleA = PaydaySchedule(
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 1,
    );
    const scheduleB = PaydaySchedule(
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 1,
    );
    expect(scheduleA, scheduleB);
    expect(scheduleA.hashCode, scheduleB.hashCode);

    final catA = CategoryRecord(
      id: 'cat-makan',
      kind: CategoryKind.expense,
      name: 'Makan',
      icon: 'Utensils',
      tone: 'makan',
      keywords: ['makan', 'nasi'],
      order: 1,
      isDefault: true,
    );
    final catB = CategoryRecord(
      id: 'cat-makan',
      kind: CategoryKind.expense,
      name: 'Makan',
      icon: 'Utensils',
      tone: 'makan',
      keywords: ['makan', 'nasi'],
      order: 1,
      isDefault: true,
    );
    final catC = CategoryRecord(
      id: 'cat-makan',
      kind: CategoryKind.expense,
      name: 'Makan',
      icon: 'Utensils',
      tone: 'makan',
      keywords: ['makan', 'bakso'],
      order: 1,
      isDefault: true,
    );
    expect(catA, catB);
    expect(catA.hashCode, catB.hashCode);
    expect(catA, isNot(catC));

    const txA = TransactionRecord(
      id: 't1',
      type: TransactionType.expense,
      amount: 15000,
      categoryId: 'cat-makan',
      note: 'Nasi',
      date: '2026-12-28',
      occurredAt: '2026-12-28T10:00:00Z',
      source: TransactionSource.quick,
      createdAt: '2026-12-28T10:00:00Z',
      updatedAt: '2026-12-28T10:00:00Z',
    );
    expect(txA, txA.copyWith());
    expect(txA, isNot(txA.copyWith(amount: 16000)));

    const tplA = TemplateRecord(
      id: 'tpl-1',
      label: 'Kopi',
      amount: 12000,
      categoryId: 'cat-jajan',
      order: 1,
      usageCount: 2,
    );
    expect(tplA, tplA.copyWith());
    expect(tplA, isNot(tplA.copyWith(usageCount: 3)));

    const settingsA = AppSettings(
      hasOnboarded: true,
      openingBalance: 500000,
      openingDate: '2026-12-01',
      nextPayday: '2027-01-01',
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 1,
      tanggalTuaThreshold: 30000,
      theme: ThemePreference.light,
    );
    const settingsB = AppSettings(
      hasOnboarded: true,
      openingBalance: 500000,
      openingDate: '2026-12-01',
      nextPayday: '2027-01-01',
      paydayRepeat: PaydayRepeat.monthly,
      paydayDay: 1,
      tanggalTuaThreshold: 30000,
      theme: ThemePreference.light,
    );
    expect(settingsA, settingsB);
    expect(settingsA.hashCode, settingsB.hashCode);

    const calcA = AllowanceCalculation(
      dailyAllowance: 50000,
      remainingToday: 35000,
      usedRatio: 0.3,
    );
    const calcB = AllowanceCalculation(
      dailyAllowance: 50000,
      remainingToday: 35000,
      usedRatio: 0.3,
    );
    expect(calcA, calcB);

    const homeA = HomeStateResult(
      state: HomeStateKind.normal,
      mood: MascotMood.smile,
      daysLeft: 4,
      currentBalance: 800000,
      spentToday: 20000,
      dailyAllowance: 205000,
      remainingToday: 185000,
      usedRatio: 0.1,
    );
    const homeB = HomeStateResult(
      state: HomeStateKind.normal,
      mood: MascotMood.smile,
      daysLeft: 4,
      currentBalance: 800000,
      spentToday: 20000,
      dailyAllowance: 205000,
      remainingToday: 185000,
      usedRatio: 0.1,
    );
    expect(homeA, homeB);
    expect(homeA.hashCode, homeB.hashCode);
  });
}
