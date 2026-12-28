import 'package:material_ui/material_ui.dart';

import '../../domain/copy.dart';
import '../../theme/app_theme.dart';

class QuickAddBar extends StatelessWidget {
  const QuickAddBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintMessage,
    required this.onSubmit,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? hintMessage;
  final VoidCallback onSubmit;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hintMessage != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                hintMessage!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.warmInk,
                ),
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: UiStrings.quickInputLabel,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSubmit(),
                    onChanged: onChanged,
                    decoration: const InputDecoration(
                      hintText: UiStrings.quickInputPlaceholder,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 48,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onSubmit,
                  child: const Icon(
                    Icons.arrow_upward_rounded,
                    semanticLabel: 'Simpan transaksi cepat',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
