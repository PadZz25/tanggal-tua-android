import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';

Future<AppDatabase> _createOnboardedDb({
  required String openingDate,
  required String nextPayday,
}) async {
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await ensureSeeded(db, currentToday: openingDate);
  await (db.update(db.settingsEntries)..where((t) => t.id.equals('main'))).write(
    SettingsEntriesCompanion(
      hasOnboarded: const Value(true),
      openingBalance: const Value(800000),
      openingDate: Value(openingDate),
      nextPayday: Value(nextPayday),
      paydayRepeat: const Value('monthly'),
      paydayDay: const Value(1),
      theme: const Value('light'),
    ),
  );
  return db;
}

void main() {
  testWidgets('midnight timer rolls todayProvider and monthly payday', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 30, 23, 59, 55);
    final db = await _createOnboardedDb(
      openingDate: '2026-11-01',
      nextPayday: '2026-12-01',
    );
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(todayProvider), '2026-11-30');
    expect(container.read(paydayRolledBannerProvider), isFalse);

    now = DateTime(2026, 12, 1, 0, 0, 1);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(container.read(todayProvider), '2026-12-01');
    expect(container.read(paydayRolledBannerProvider), isTrue);
    final settings = await (db.select(
      db.settingsEntries,
    )..where((t) => t.id.equals('main'))).getSingle();
    expect(settings.nextPayday, '2027-01-01');
  });

  testWidgets('foreground resume rolls date and payday before timer fires', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 30, 10, 0, 0);
    final db = await _createOnboardedDb(
      openingDate: '2026-11-01',
      nextPayday: '2026-12-01',
    );
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(todayProvider), '2026-11-30');
    expect(container.read(paydayRolledBannerProvider), isFalse);

    now = DateTime(2026, 12, 1, 8, 0, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(container.read(todayProvider), '2026-12-01');
    expect(container.read(paydayRolledBannerProvider), isTrue);
    final settings = await (db.select(
      db.settingsEntries,
    )..where((t) => t.id.equals('main'))).getSingle();
    expect(settings.nextPayday, '2027-01-01');
  });

  testWidgets('dispose cancels midnight timer cleanly', (tester) async {
    final now = DateTime(2026, 11, 30, 10, 0, 0);
    final db = await _createOnboardedDb(
      openingDate: '2026-11-01',
      nextPayday: '2026-12-01',
    );
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
