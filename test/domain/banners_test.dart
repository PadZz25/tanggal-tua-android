import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/banners.dart';

void main() {
  test('shouldShowBackupReminder checks count, snooze, invalid date, and 30-day window', () {
    expect(
      shouldShowBackupReminder(
        transactionsCount: 9,
        lastExportAt: null,
        backupSnoozeUntil: null,
        today: '2026-12-31',
      ),
      isFalse,
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 10,
        lastExportAt: null,
        backupSnoozeUntil: null,
        today: '2026-12-31',
      ),
      isTrue,
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 15,
        lastExportAt: null,
        backupSnoozeUntil: '2027-01-02',
        today: '2026-12-31',
      ),
      isFalse,
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 15,
        lastExportAt: null,
        backupSnoozeUntil: '2026-12-31',
        today: '2026-12-31',
      ),
      isTrue,
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 15,
        lastExportAt: '2026-12-01T10:00:00Z',
        backupSnoozeUntil: null,
        today: '2026-12-31',
      ),
      isFalse, // exactly 30 days
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 15,
        lastExportAt: '2026-11-30T10:00:00Z',
        backupSnoozeUntil: null,
        today: '2026-12-31',
      ),
      isTrue, // 31 days
    );
    expect(
      shouldShowBackupReminder(
        transactionsCount: 15,
        lastExportAt: 'bad-date-value',
        backupSnoozeUntil: null,
        today: '2026-12-31',
      ),
      isTrue,
    );
  });

  test('pickHomeBanner enforces strict priority order', () {
    expect(
      pickHomeBanner(
        payday: true,
        reminder: true,
        budget: true,
        iosInstall: true,
        backup: true,
      ),
      HomeBannerKind.payday,
    );
    expect(
      pickHomeBanner(
        payday: false,
        reminder: true,
        budget: true,
        iosInstall: true,
        backup: true,
      ),
      HomeBannerKind.reminder,
    );
    expect(
      pickHomeBanner(
        payday: false,
        reminder: false,
        budget: true,
        iosInstall: true,
        backup: true,
      ),
      HomeBannerKind.budget,
    );
    expect(
      pickHomeBanner(
        payday: false,
        reminder: false,
        budget: false,
        iosInstall: true,
        backup: true,
      ),
      HomeBannerKind.iosInstall,
    );
    expect(
      pickHomeBanner(
        payday: false,
        reminder: false,
        budget: false,
        backup: true,
      ),
      HomeBannerKind.backup,
    );
    expect(
      pickHomeBanner(
        payday: false,
        reminder: false,
        budget: false,
        backup: false,
      ),
      isNull,
    );
  });
}
