import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/app.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/theme/app_theme.dart';

void main() {
  testWidgets('bottom NavigationBar matches web bar styling and clock icon', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);

    await ensureSeeded(db, currentToday: '2026-11-22');
    await (db.update(db.settingsEntries)..where((t) => t.id.equals('main')))
        .write(
          const SettingsEntriesCompanion(
            hasOnboarded: Value(true),
            openingBalance: Value(800000),
            openingDate: Value('2026-11-01'),
            nextPayday: Value('2026-12-01'),
            paydayRepeat: Value('monthly'),
            paydayDay: Value(1),
            theme: Value('light'),
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
        ],
        child: const TanggalTuaApp(),
      ),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.destinations.length, 3);
    expect(navBar.height, isNull);

    final theme = appLightTheme.navigationBarTheme;
    expect(theme.height, 64);
    expect(theme.indicatorShape, isA<StadiumBorder>());

    final selectedLabel = theme.labelTextStyle!.resolve({WidgetState.selected});
    final idleLabel = theme.labelTextStyle!.resolve({});
    expect(selectedLabel?.fontSize, 11);
    expect(selectedLabel?.fontWeight, FontWeight.w800);
    expect(idleLabel?.fontSize, 11);
    expect(idleLabel?.fontWeight, FontWeight.w700);
    expect(theme.iconTheme!.resolve({})?.size, 19);

    final riwayatDest = navBar.destinations[1] as NavigationDestination;
    expect(riwayatDest.label, 'Riwayat');
    expect((riwayatDest.icon as Icon).icon, Icons.schedule_outlined);
    expect((riwayatDest.selectedIcon as Icon).icon, Icons.schedule_rounded);

    final ringkasanDest = navBar.destinations[2] as NavigationDestination;
    expect(ringkasanDest.label, 'Ringkasan');
    expect((ringkasanDest.icon as Icon).icon, Icons.pie_chart_outline_rounded);
    expect((ringkasanDest.selectedIcon as Icon).icon, Icons.pie_chart_rounded);

    final borderWrapper = tester.widget<Container>(
      find.ancestor(
        of: find.byType(NavigationBar),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = borderWrapper.decoration as BoxDecoration;
    expect(
      (decoration.border as Border).top,
      BorderSide(color: AppColors.light.border),
    );

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('Pengaturan'), findsNothing);

    // Gear icon in Beranda header pushes SettingsScreen with a back button.
    final gear = find.byTooltip('Pengaturan');
    expect(gear, findsOneWidget);
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.byTooltip('Kembali'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsOneWidget);
  });
}
