import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<({T value, String label})> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final outerRadius = BorderRadius.circular(22);

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: outerRadius,
        side: BorderSide(color: colors.borderControl),
      ),
      child: Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0)
              SizedBox(
                width: 1,
                height: 24,
                child: ColoredBox(
                  color:
                      segments[i].value == selected ||
                          segments[i - 1].value == selected
                      ? Colors.transparent
                      : colors.borderControl.withValues(alpha: 0.45),
                ),
              ),
            Expanded(
              child: _SegmentItem(
                label: segments[i].label,
                selected: segments[i].value == selected,
                isFirst: i == 0,
                isLast: i == segments.length - 1,
                onTap: () => onChanged(segments[i].value),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.horizontal(
      left: isFirst ? const Radius.circular(21) : Radius.zero,
      right: isLast ? const Radius.circular(21) : Radius.zero,
    );

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? colors.coin : Colors.transparent,
            borderRadius: radius,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: colors.coinInk,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? colors.coinInk : colors.ink,
                      ),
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
