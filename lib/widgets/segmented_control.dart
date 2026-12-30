import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum AppSegmentedVariant { primary, surfacePill, primaryChecked }

class AppSegmentedControl<T> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.variant = AppSegmentedVariant.primary,
    this.selectedTextColorFor,
  });

  final List<({T value, String label})> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final AppSegmentedVariant variant;
  final Color Function(T value)? selectedTextColorFor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    if (variant == AppSegmentedVariant.primaryChecked) {
      return Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _CheckedSegmentButton(
                label: segments[i].label,
                selected: segments[i].value == selected,
                onTap: () => onChanged(segments[i].value),
              ),
            ),
          ],
        ],
      );
    }

    final isSurfacePill = variant == AppSegmentedVariant.surfacePill;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isSurfacePill ? colors.bg : colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _PillSegmentItem(
                  label: segments[i].label,
                  selected: segments[i].value == selected,
                  activeBg: isSurfacePill ? colors.surface : colors.primary,
                  activeFg:
                      selectedTextColorFor != null
                          ? selectedTextColorFor!(segments[i].value)
                          : (isSurfacePill ? colors.ink : colors.onPrimary),
                  minHeight: isSurfacePill ? 44 : 40,
                  onTap: () => onChanged(segments[i].value),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PillSegmentItem extends StatelessWidget {
  const _PillSegmentItem({
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    required this.minHeight,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final double minHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? activeBg : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: minHeight >= 44 ? 14 : 13,
                    fontWeight: FontWeight.w800,
                    color: selected ? activeFg : colors.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckedSegmentButton extends StatelessWidget {
  const _CheckedSegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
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
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: selected ? colors.onPrimary : colors.ink,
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
