import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/data/database.dart';
import 'package:tanggaltua/data/providers.dart';
import 'package:tanggaltua/data/repositories.dart';
import 'package:tanggaltua/data/seed.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/features/goals/goal_detail_screen.dart';
import 'package:tanggaltua/features/home/home_screen.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/app_toast.dart';

class _FixedToday extends TodayNotifier {
  @override
  String build() => '2026-11-22';
}

void main() {
  testWidgets(
    'Beranda primary goal row opens detail, locked tx Buka toast opens detail, and milestone shows cheer bubble',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await ensureSeeded(db, currentToday: '2026-11-22');
      final repo = TanggalTuaRepository(db);
      await repo.completeOnboarding(
        openingBalance: 600000,
        openingDate: '2026-11-01',
        nextPayday: '2026-12-02',
        paydayRepeat: PaydayRepeat.monthly,
        paydayDay: 2,
        theme: ThemePreference.light,
      );
      final goal = await repo.createGoal(
        name: 'Ganti SSD',
        targetAmount: 100000,
        deadline: '2026-12-20',
        today: '2026-11-22',
      );
      await repo.depositToGoal(
        goalId: goal.id,
        amount: 20000,
        today: '2026-11-22',
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: appLightTheme,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    HomeScreen(),
                    AppToastOverlay(bottomOffset: 14),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Primary goal card sits below Today transactions on Beranda.
      final goalCardFinder = find.byKey(const ValueKey('home_primary_goal_card'));
      await tester.scrollUntilVisible(
        goalCardFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Target · Ganti SSD'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);

      // Tapping locked savings row shows concise PA-10 toast with Buka action.
      await tester.scrollUntilVisible(
        find.text('Sisihkan · Ganti SSD'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Sisihkan · Ganti SSD'));
      await tester.pumpAndSettle();
      expect(find.text('Atur lewat halaman Target'), findsOneWidget);
      expect(find.text('Buka'), findsOneWidget);

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.byType(GoalDetailScreen), findsOneWidget);

      // Deposit 10rb to cross 25% milestone -> triggers mascot cheer bubble on Beranda.
      await tester.tap(find.widgetWithText(FilledButton, 'Sisihkan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '10rb');
      await tester.tap(find.widgetWithText(FilledButton, 'Sisihkan').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Target Ganti SSD capai 25%!'),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Target Ganti SSD capai 25%!'), findsOneWidget);
    },
  );
}
