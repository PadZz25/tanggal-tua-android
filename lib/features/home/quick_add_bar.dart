import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/copy.dart';
import '../../domain/models.dart';
import '../../domain/parser/parse_quick_add.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';

class QuickAddBar extends ConsumerStatefulWidget {
  const QuickAddBar({super.key});

  @override
  ConsumerState<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends ConsumerState<QuickAddBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _hintMessage;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd() async {
    final openingDate = ref.read(settingsProvider).value?.openingDate;
    final categories = ref.read(categoriesProvider).value ?? const [];
    final currentToday = ref.read(todayProvider);
    if (openingDate == null) return;

    final result = parseQuickAdd(
      _controller.text,
      today: currentToday,
      categories: categories,
      openingDate: openingDate,
    );

    switch (result) {
      case ParseFailure(:final hint):
        setState(() => _hintMessage = hint);
      case ParseSuccess():
        final toastNotifier = ref.read(toastProvider.notifier);
        final mascotReaction = ref.read(mascotReactionTickProvider.notifier);
        final repo = ref.read(repositoryProvider);
        final created = await repo.addTransaction(
          type: result.type,
          amount: result.amount,
          categoryId: result.categoryId,
          note: result.note,
          date: result.date,
          source: TransactionSource.quick,
        );
        HapticFeedback.lightImpact();
        mascotReaction.trigger();
        if (!mounted) return;
        _controller.clear();
        if (_hintMessage != null) setState(() => _hintMessage = null);
        toastNotifier.show(
          message: formatSavedToastMessage(created),
          onUndo: () => repo.deleteTransaction(created.id),
        );
    }
  }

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
          if (_hintMessage != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                _hintMessage!,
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
                    controller: _controller,
                    focusNode: _focusNode,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submitQuickAdd(),
                    onChanged: (_) {
                      if (_hintMessage != null) {
                        setState(() => _hintMessage = null);
                      }
                    },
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
                  onPressed: _submitQuickAdd,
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
