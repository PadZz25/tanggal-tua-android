import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/theme/app_theme.dart';
import 'package:tanggaltua/widgets/payday_schedule_control.dart';

void main() {
  testWidgets(
    'PaydayScheduleControl switches repeat modes, picks weekdays, and shows error',
    (tester) async {
      var repeat = PaydayRepeat.monthly;
      var weekday = 1;
      const today = '2026-11-22';
      const nextPayday = '2026-12-01';
      String? dateError;

      Widget buildWidget(VoidCallback refresh) => MaterialApp(
        theme: appLightTheme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: PaydayScheduleControl(
              today: today,
              paydayRepeat: repeat,
              paydayWeekday: weekday,
              nextPayday: nextPayday,
              dateLabel: 'Tanggal kiriman berikutnya',
              dateError: dateError,
              onRepeatChange: (next) {
                repeat = next;
                refresh();
              },
              onWeekdayChange: (day) {
                weekday = day;
                refresh();
              },
              onDateChange: (_) {},
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => buildWidget(() => setState(() {})),
        ),
      );

      expect(find.text('9 hari lagi dari hari ini'), findsOneWidget);

      await tester.tap(find.text('Tiap minggu'));
      await tester.pumpAndSettle();

      for (final d in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) {
        expect(find.text(d), findsOneWidget);
      }
      expect(
        find.text('Kiriman berikutnya: Senin, 23 Nov (1 hari lagi)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Jum'));
      await tester.pumpAndSettle();
      expect(weekday, 5);
      expect(
        find.text('Kiriman berikutnya: Jumat, 27 Nov (5 hari lagi)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Tidak'));
      await tester.pumpAndSettle();
      expect(repeat, PaydayRepeat.none);
      expect(find.text('9 hari lagi dari hari ini'), findsOneWidget);

      dateError = 'Pilih tanggal kiriman setelah hari ini';
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => buildWidget(() => setState(() {})),
        ),
      );
      expect(find.text('Pilih tanggal kiriman setelah hari ini'), findsOneWidget);
    },
  );
}
