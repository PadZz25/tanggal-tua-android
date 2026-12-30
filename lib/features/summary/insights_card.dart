import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../domain/insights.dart';
import '../../theme/app_theme.dart';

class InsightsCard extends StatefulWidget {
  const InsightsCard({super.key, required this.insights});

  final List<InsightItem> insights;

  @override
  State<InsightsCard> createState() => _InsightsCardState();
}

class _InsightsCardState extends State<InsightsCard> {
  String? _expandedId;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 16,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Insight',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
            ],
          ),
          if (widget.insights.isEmpty) ...[
            const SizedBox(height: 10),
            Text(
              UiStrings.summaryInsightsEmpty,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.4,
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (var i = 0; i < widget.insights.length; i++) ...[
              if (i > 0) Divider(height: 18, color: colors.borderSoft),
              _InsightRow(
                item: widget.insights[i],
                expanded: _expandedId == widget.insights[i].id,
                disableAnim: disableAnim,
                onToggle: () {
                  final id = widget.insights[i].id;
                  setState(() => _expandedId = _expandedId == id ? null : id);
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.item,
    required this.expanded,
    required this.disableAnim,
    required this.onToggle,
  });

  final InsightItem item;
  final bool expanded;
  final bool disableAnim;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final chevron = Icon(
      Icons.expand_more_rounded,
      size: 16,
      color: colors.primary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          item.text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.ink,
            height: 1.35,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            button: true,
            expanded: expanded,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onToggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Kenapa muncul?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (disableAnim)
                        Transform.rotate(
                          angle: expanded ? 3.14159265 : 0,
                          child: chevron,
                        )
                      else
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: chevron,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              item.explanation,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.muted,
                height: 1.45,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
