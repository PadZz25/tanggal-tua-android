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
    case 'MoreHorizontal':
    default:
      return Icons.more_horiz_rounded;
  }
}

class CategoryIconBadge extends StatelessWidget {
  const CategoryIconBadge({
    super.key,
    required this.category,
    this.size = 40,
    this.iconSize = 20,
  });

  final CategoryRecord? category;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final tone = context.appColors.toneFor(category?.tone ?? 'lainnya');
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Icon(
        iconDataForCategory(category?.icon ?? 'MoreHorizontal'),
        size: iconSize,
        color: tone.ink,
      ),
    );
  }
}
