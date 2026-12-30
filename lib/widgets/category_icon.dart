import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../theme/app_theme.dart';

IconData iconDataForCategory(String iconName) {
  switch (iconName) {
    case 'Utensils':
      return Icons.restaurant_rounded;
    case 'Coffee':
      return Icons.local_cafe_rounded;
    case 'Bus':
      return Icons.directions_bus_rounded;
    case 'Home':
      return Icons.home_rounded;
    case 'Wifi':
      return Icons.wifi_rounded;
    case 'BookOpen':
      return Icons.menu_book_rounded;
    case 'ShoppingBag':
      return Icons.shopping_bag_rounded;
    case 'Film':
      return Icons.movie_rounded;
    case 'HeartHandshake':
      return Icons.volunteer_activism_rounded;
    case 'Briefcase':
      return Icons.work_rounded;
    case 'GraduationCap':
      return Icons.school_rounded;
    case 'PlusCircle':
      return Icons.add_circle_outline_rounded;
    case 'PiggyBank':
      return Icons.savings_rounded;
    case 'SlidersHorizontal':
      return Icons.tune_rounded;
    case 'MoreHorizontal':
    default:
      return Icons.more_horiz_rounded;
  }
}

class CategoryIconBadge extends StatelessWidget {
  const CategoryIconBadge({
    super.key,
    required this.category,
    this.isAdjustment = false,
    this.size = 40,
    this.iconSize,
  });

  final CategoryRecord? category;
  final bool isAdjustment;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final toneName = isAdjustment ? 'transport' : (category?.tone ?? 'lainnya');
    final iconName = isAdjustment
        ? 'SlidersHorizontal'
        : (category?.icon ?? 'MoreHorizontal');
    final tone = context.appColors.toneFor(toneName);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        iconDataForCategory(iconName),
        size: iconSize ?? (size * 0.48).roundToDouble(),
        color: tone.ink,
      ),
    );
  }
}

class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconName,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? iconName;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? colors.primaryTint : colors.surface,
            borderRadius: radius,
            border: Border.all(
              color: selected ? colors.primary : colors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (iconName != null) ...[
                    Icon(
                      iconDataForCategory(iconName!),
                      size: 16,
                      color: selected ? colors.primary : colors.muted,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected ? colors.primary : colors.ink,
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
