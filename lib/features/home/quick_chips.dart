import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/money.dart';
import '../../theme/app_theme.dart';

class QuickChips extends StatelessWidget {
  const QuickChips({
    super.key,
    required this.templates,
    required this.onTapTemplate,
    required this.onAddTemplate,
  });

  final List<TemplateRecord> templates;
  final ValueChanged<TemplateRecord> onTapTemplate;
  final VoidCallback onAddTemplate;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sorted = [...templates]
      ..sort((a, b) {
        final byUsage = b.usageCount.compareTo(a.usageCount);
        if (byUsage != 0) return byUsage;
        return a.order.compareTo(b.order);
      });
    final top = sorted.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          UiStrings.quickSectionLabel,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...top.map(
                (tpl) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    backgroundColor: colors.surface,
                    side: BorderSide(color: colors.border),
                    label: Text(
                      '${tpl.label} · ${formatHeroShort(tpl.amount)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    onPressed: () => onTapTemplate(tpl),
                  ),
                ),
              ),
              ActionChip(
                materialTapTargetSize: MaterialTapTargetSize.padded,
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.borderControl),
                avatar: Icon(Icons.add_rounded, size: 18, color: colors.ink),
                label: Text(
                  'Tambah',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
                onPressed: onAddTemplate,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
