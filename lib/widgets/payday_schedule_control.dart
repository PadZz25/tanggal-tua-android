import 'package:material_ui/material_ui.dart';

import '../domain/copy.dart';
import '../domain/dates.dart';
import '../domain/models.dart';
import '../theme/app_theme.dart';
import 'segmented_control.dart';

class PaydayScheduleControl extends StatelessWidget {
  const PaydayScheduleControl({
    super.key,
    required this.today,
    required this.paydayRepeat,
    required this.paydayWeekday,
    required this.nextPayday,
    required this.dateLabel,
    this.dateError,
    required this.onRepeatChange,
    required this.onWeekdayChange,
    required this.onDateChange,
  });

  final String today;
  final PaydayRepeat paydayRepeat;
  final int paydayWeekday;
  final String nextPayday;
  final String dateLabel;
  final String? dateError;
  final ValueChanged<PaydayRepeat> onRepeatChange;
  final ValueChanged<int> onWeekdayChange;
  final ValueChanged<String> onDateChange;

  Future<void> _pickDate(BuildContext context) async {
    final tomorrow = dateFromString(addDays(today, 1));
    final initial = dateFromString(nextPayday);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(tomorrow) ? tomorrow : initial,
      firstDate: tomorrow,
      lastDate: DateTime(tomorrow.year + 2, 12, 31),
      helpText: dateLabel,
    );
    if (picked != null) {
      onDateChange(toDateString(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final weeklyNextPayday = getNextWeeklyPayday(today, paydayWeekday);
    final weeklyDaysLeft = daysBetween(today, weeklyNextPayday);
    final dateDaysLeft = daysBetween(today, nextPayday);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          UiStrings.paydayRepeatLabel,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        AppSegmentedControl<PaydayRepeat>(
          variant: AppSegmentedVariant.primaryChecked,
          segments: const [
            (value: PaydayRepeat.none, label: UiStrings.paydayRepeatNone),
            (value: PaydayRepeat.weekly, label: UiStrings.paydayRepeatWeekly),
            (value: PaydayRepeat.monthly, label: UiStrings.paydayRepeatMonthly),
          ],
          selected: paydayRepeat,
          onChanged: onRepeatChange,
        ),
        const SizedBox(height: 12),
        if (paydayRepeat == PaydayRepeat.weekly) ...[
          Text(
            UiStrings.paydayWeekdayLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final itemWidth = (constraints.maxWidth - gap * 3) / 4;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < daysShortId.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: _WeekdayChip(
                        shortLabel: daysShortId[i],
                        fullLabel: daysFullId[i],
                        selected: paydayWeekday == i + 1,
                        onTap: () => onWeekdayChange(i + 1),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${UiStrings.paydayWeeklyPreviewPrefix} ${formatWeekdayShortDate(weeklyNextPayday)} ($weeklyDaysLeft hari lagi)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
        ] else ...[
          Text(
            dateLabel,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: colors.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colors.borderControl),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _pickDate(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatWeekdayShortDate(nextPayday),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (dateDaysLeft > 0) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '$dateDaysLeft hari lagi dari hari ini',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
          ],
          if (dateError != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                dateError!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.warmInk,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _WeekdayChip extends StatelessWidget {
  const _WeekdayChip({
    required this.shortLabel,
    required this.fullLabel,
    required this.selected,
    required this.onTap,
  });

  final String shortLabel;
  final String fullLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      label: fullLabel,
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.primary : colors.bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.primary : colors.borderControl,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: colors.onPrimary,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    shortLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: selected ? colors.onPrimary : colors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
