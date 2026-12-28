import '../copy.dart';
import '../dates.dart';
import '../models.dart';
import '../money.dart';
import 'keywords.dart';

class _AmountCandidate {
  const _AmountCandidate({
    required this.start,
    required this.end,
    required this.value,
    required this.hasPlusPrefix,
  });

  final int start;
  final int end;
  final int value;
  final bool hasPlusPrefix;
}

String normalizeForMatching(String text) {
  return text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s.,]+', unicode: true), ' ')
      .replaceAll(RegExp(r'(?<!\d)[.,]|[.,](?!\d)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

bool _hasWholePhrase(String normalizedHaystack, String phraseLower) {
  final pattern = RegExp(
    '(?:^|\\s)${RegExp.escape(phraseLower)}(?=\\s|\$)',
    caseSensitive: false,
  );
  return pattern.hasMatch(normalizedHaystack);
}

int _findPhraseIndex(String normalizedHaystack, String phraseLower) {
  final pattern = RegExp(
    '(?:^|\\s)(${RegExp.escape(phraseLower)})(?=\\s|\$)',
    caseSensitive: false,
  );
  final match = pattern.firstMatch(normalizedHaystack);
  if (match == null) return -1;
  final full = match.group(0)!;
  final captured = match.group(1)!;
  return match.start + (full.length - captured.length);
}

final RegExp _directionToPersonRegex = RegExp(
  r'(?:^|\s)(?:(?:transfer|tf|kirim|kiriman|uang|dana|bayar|kasih|traktir)\s+ke\s+\p{L}+|ke\s+(?:ortu|orang\s+tua|teman|temen|kawan|adik|adek|kakak|abang|ibu|bapak|mama|papa|ayah|bunda|pacar|doi))(?=\s|$)',
  caseSensitive: false,
  unicode: true,
);

List<_AmountCandidate> _extractAmountCandidates(String input) {
  final candidates = <_AmountCandidate>[];
  final tokenRegex = RegExp(
    r'(?:^|\s)(\+)?(?:(rp)\s*(\d+(?:[.,]\d{3})+|\d+(?:[.,]\d+)?)\s*(rb|ribu|k|jt|juta)?|(\d+(?:[.,]\d+)?)\s*(rb|ribu|k|jt|juta)|(\d+(?:\.\d{3})+|\d+))(?=\s|$)',
    caseSensitive: false,
  );

  for (final match in tokenRegex.allMatches(input)) {
    final full = match.group(0)!;
    final leadingWhitespace =
        (full.startsWith(' ') || full.startsWith('\t')) ? 1 : 0;
    final tokenStart = match.start + leadingWhitespace;
    final tokenEnd = match.end;
    final hasPlusPrefix = match.group(1) == '+';

    if (match.group(2) != null) {
      final rawNum = match.group(3)!;
      final unit = match.group(4)?.toLowerCase();
      if (unit != null) {
        final numeric = double.tryParse(rawNum.replaceAll(',', '.')) ?? 0;
        final mult = (unit == 'jt' || unit == 'juta') ? 1000000 : 1000;
        candidates.add(
          _AmountCandidate(
            start: tokenStart,
            end: tokenEnd,
            value: (numeric * mult).round(),
            hasPlusPrefix: hasPlusPrefix,
          ),
        );
      } else {
        var numeric = 0;
        if (RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(rawNum)) {
          numeric = int.tryParse(rawNum.replaceAll('.', '')) ?? 0;
        } else if (RegExp(r'^\d{1,3}(?:,\d{3})+$').hasMatch(rawNum)) {
          numeric = int.tryParse(rawNum.replaceAll(',', '')) ?? 0;
        } else if (RegExp(r'^\d+$').hasMatch(rawNum)) {
          numeric = int.tryParse(rawNum) ?? 0;
        }
        candidates.add(
          _AmountCandidate(
            start: tokenStart,
            end: tokenEnd,
            value: numeric,
            hasPlusPrefix: hasPlusPrefix,
          ),
        );
      }
      continue;
    }

    if (match.group(5) != null && match.group(6) != null) {
      final rawNum = match.group(5)!.replaceAll(',', '.');
      final unit = match.group(6)!.toLowerCase();
      final numeric = double.tryParse(rawNum) ?? 0;
      final mult = (unit == 'jt' || unit == 'juta') ? 1000000 : 1000;
      candidates.add(
        _AmountCandidate(
          start: tokenStart,
          end: tokenEnd,
          value: (numeric * mult).round(),
          hasPlusPrefix: hasPlusPrefix,
        ),
      );
      continue;
    }

    if (match.group(7) != null) {
      final digitsOnly = match.group(7)!.replaceAll('.', '');
      final numeric = int.tryParse(digitsOnly);
      if (numeric != null && numeric >= 1000) {
        candidates.add(
          _AmountCandidate(
            start: tokenStart,
            end: tokenEnd,
            value: numeric,
            hasPlusPrefix: hasPlusPrefix,
          ),
        );
      }
    }
  }

  return candidates;
}

TransactionType detectTransactionType(
  String textWithoutAmount,
  bool hasPlusPrefix,
) {
  // 1. Leading "+" forces income.
  if (hasPlusPrefix) return TransactionType.income;

  final normalized = normalizeForMatching(textWithoutAmount);
  if (normalized.isEmpty) return TransactionType.expense;

  // 2. Explicit expense markers or direction "ke <person>" override income words.
  if (expenseMarkers.any((m) => _hasWholePhrase(normalized, m)) ||
      _directionToPersonRegex.hasMatch(normalized)) {
    return TransactionType.expense;
  }

  // 3. Strong income keywords.
  if (strongIncomeKeywords.any((kw) => _hasWholePhrase(normalized, kw))) {
    return TransactionType.income;
  }

  // 4. Weak income keywords.
  if (weakIncomeKeywords.any((kw) => _hasWholePhrase(normalized, kw))) {
    return TransactionType.income;
  }

  // 5. Default to expense.
  return TransactionType.expense;
}

String _matchCategory(
  String rawText,
  TransactionType type,
  List<CategoryRecord> categories,
) {
  final normalized = normalizeForMatching(rawText);
  final targetKind = type == TransactionType.income
      ? CategoryKind.income
      : CategoryKind.expense;
  final relevant = categories
      .where((c) => c.kind == targetKind && !c.isSystem)
      .toList();

  String? bestCategoryId;
  var earliestIndex = 1 << 30;
  var longestKeywordLen = 0;

  for (final cat in relevant) {
    for (final kw in cat.keywords) {
      final kwNormalized = normalizeForMatching(kw);
      if (kwNormalized.isEmpty) continue;
      final idx = _findPhraseIndex(normalized, kwNormalized);
      if (idx != -1) {
        if (idx < earliestIndex ||
            (idx == earliestIndex && kwNormalized.length > longestKeywordLen)) {
          earliestIndex = idx;
          longestKeywordLen = kwNormalized.length;
          bestCategoryId = cat.id;
        }
      }
    }
  }

  if (bestCategoryId != null) return bestCategoryId;

  for (final cat in relevant) {
    if (cat.name.toLowerCase() == 'lainnya') return cat.id;
  }
  if (relevant.isNotEmpty) return relevant.last.id;
  return type == TransactionType.income
      ? 'cat-lainnya-income'
      : 'cat-lainnya-expense';
}

String _capitalizeFirst(String text) {
  if (text.isEmpty) return text;
  return text[0].toUpperCase() + text.substring(1);
}

ParseResult parseQuickAdd(
  String input, {
  required String today,
  required List<CategoryRecord> categories,
  String? openingDate,
}) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return ParseFailure(
      error: ParseErrorCode.empty,
      hint: parserHints[ParseErrorCode.empty]!,
    );
  }

  final candidates = _extractAmountCandidates(trimmed);
  if (candidates.isEmpty) {
    return ParseFailure(
      error: ParseErrorCode.noAmount,
      hint: parserHints[ParseErrorCode.noAmount]!,
    );
  }
  if (candidates.length > 1) {
    return ParseFailure(
      error: ParseErrorCode.multipleAmounts,
      hint: parserHints[ParseErrorCode.multipleAmounts]!,
    );
  }

  final candidate = candidates.first;
  if (candidate.value <= 0) {
    return ParseFailure(
      error: ParseErrorCode.invalidAmount,
      hint: parserHints[ParseErrorCode.invalidAmount]!,
    );
  }
  if (candidate.value < minAmount || candidate.value > maxAmount) {
    return ParseFailure(
      error: ParseErrorCode.outOfRange,
      hint: parserHints[ParseErrorCode.outOfRange]!,
    );
  }

  var remainingText =
      '${trimmed.substring(0, candidate.start)} ${trimmed.substring(candidate.end)}'
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  var targetDate = today;
  final kemarinRegex = RegExp(r'(?:^|\s)kemarin(?=\s|$)', caseSensitive: false);
  if (kemarinRegex.hasMatch(remainingText)) {
    targetDate = addDays(today, -1);
    remainingText = remainingText
        .replaceAll(kemarinRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  if (openingDate != null && targetDate.compareTo(openingDate) < 0) {
    return ParseFailure(
      error: ParseErrorCode.beforeOpeningDate,
      hint: parserHints[ParseErrorCode.beforeOpeningDate]!,
    );
  }

  var hasStandalonePlus = false;
  if (remainingText.startsWith('+')) {
    hasStandalonePlus = true;
    remainingText = remainingText.substring(1).trim();
  }

  final txType = detectTransactionType(
    remainingText,
    candidate.hasPlusPrefix || hasStandalonePlus,
  );

  final defaultNote = txType == TransactionType.income
      ? 'Pemasukan'
      : 'Pengeluaran';
  final cleanedNote = remainingText.isNotEmpty
      ? _capitalizeFirst(remainingText)
      : defaultNote;
  final note = cleanedNote.length > 80
      ? cleanedNote.substring(0, 80)
      : cleanedNote;
  final categoryId = _matchCategory(remainingText, txType, categories);

  return ParseSuccess(
    type: txType,
    amount: candidate.value,
    note: note,
    categoryId: categoryId,
    date: targetDate,
  );
}
