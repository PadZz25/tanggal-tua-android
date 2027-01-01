import '../copy.dart';
import '../dates.dart';
import '../models.dart';
import '../money.dart';
import 'keyword_overrides.dart';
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

class QuickAddDraft {
  const QuickAddDraft({
    required this.note,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.date,
  });

  final String note;
  final int? amount;
  final TransactionType type;
  final String? categoryId;
  final String date;
}

String normalizeForMatching(String text) => normalizeMatchingText(text);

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
  if (hasPlusPrefix) return TransactionType.income;

  final normalized = normalizeForMatching(textWithoutAmount);
  if (normalized.isEmpty) return TransactionType.expense;

  if (expenseMarkers.any((m) => _hasWholePhrase(normalized, m)) ||
      _directionToPersonRegex.hasMatch(normalized)) {
    return TransactionType.expense;
  }

  if (strongIncomeKeywords.any((kw) => _hasWholePhrase(normalized, kw))) {
    return TransactionType.income;
  }

  if (weakIncomeKeywords.any((kw) => _hasWholePhrase(normalized, kw))) {
    return TransactionType.income;
  }

  return TransactionType.expense;
}

String? _matchBuiltInCategory(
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

  return bestCategoryId;
}

String _fallbackCategoryForType(
  TransactionType type,
  List<CategoryRecord> categories,
) {
  final targetKind = type == TransactionType.income
      ? CategoryKind.income
      : CategoryKind.expense;
  final relevant = categories
      .where((c) => c.kind == targetKind && !c.isSystem)
      .toList();
  for (final cat in relevant) {
    if (cat.name.toLowerCase() == 'lainnya') return cat.id;
  }
  if (relevant.isNotEmpty) return relevant.last.id;
  return type == TransactionType.income
      ? 'cat-lainnya-income'
      : 'cat-lainnya-expense';
}

String matchCategoryForType(
  String rawText,
  TransactionType type,
  List<CategoryRecord> categories,
) {
  return _matchBuiltInCategory(rawText, type, categories) ??
      _fallbackCategoryForType(type, categories);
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
  List<KeywordOverrideRecord> overrides = const [],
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

  final validExpenseIds = {
    for (final c in categories)
      if (c.kind == CategoryKind.expense && !c.isSystem) c.id,
  };
  final validIncomeIds = {
    for (final c in categories)
      if (c.kind == CategoryKind.income && !c.isSystem) c.id,
  };
  final explicitPlus = candidate.hasPlusPrefix || hasStandalonePlus;
  final exactOverride = overrides.isEmpty
      ? null
      : matchKeywordOverride(
          remainingText,
          overrides,
          validExpenseCategoryIds: validExpenseIds,
          validIncomeCategoryIds: validIncomeIds,
        );

  final TransactionType txType;
  final String categoryId;
  if (explicitPlus) {
    txType = TransactionType.income;
    if (exactOverride?.type == TransactionType.income) {
      categoryId = exactOverride!.categoryId;
    } else {
      final builtInCat = _matchBuiltInCategory(
        remainingText,
        TransactionType.income,
        categories,
      );
      if (builtInCat != null) {
        categoryId = builtInCat;
      } else {
        final relaxedIncome = overrides.isEmpty
            ? null
            : matchRelaxedKeywordOverride(
                remainingText,
                overrides,
                validExpenseCategoryIds: validExpenseIds,
                validIncomeCategoryIds: validIncomeIds,
                requiredType: TransactionType.income,
              );
        categoryId = relaxedIncome?.categoryId ??
            _fallbackCategoryForType(TransactionType.income, categories);
      }
    }
  } else if (exactOverride != null) {
    // Tier 1: full override phrase appears in input.
    txType = exactOverride.type;
    categoryId = exactOverride.categoryId;
  } else {
    // Tier 2: built-in rules.
    final builtInType = detectTransactionType(remainingText, false);
    final builtInCat = _matchBuiltInCategory(
      remainingText,
      builtInType,
      categories,
    );
    if (builtInCat != null) {
      txType = builtInType;
      categoryId = builtInCat;
    } else if (builtInType == TransactionType.income) {
      // Keep built-in income type; allow Tier 3 only for income overrides.
      final relaxedIncome = overrides.isEmpty
          ? null
          : matchRelaxedKeywordOverride(
              remainingText,
              overrides,
              validExpenseCategoryIds: validExpenseIds,
              validIncomeCategoryIds: validIncomeIds,
              requiredType: TransactionType.income,
            );
      txType = TransactionType.income;
      categoryId = relaxedIncome?.categoryId ??
          _fallbackCategoryForType(TransactionType.income, categories);
    } else {
      // Tier 3: relaxed override containing all meaningful input words.
      final relaxed = overrides.isEmpty
          ? null
          : matchRelaxedKeywordOverride(
              remainingText,
              overrides,
              validExpenseCategoryIds: validExpenseIds,
              validIncomeCategoryIds: validIncomeIds,
            );
      if (relaxed != null) {
        txType = relaxed.type;
        categoryId = relaxed.categoryId;
      } else {
        // Tier 4: Lainnya fallback.
        txType = TransactionType.expense;
        categoryId = _fallbackCategoryForType(
          TransactionType.expense,
          categories,
        );
      }
    }
  }

  final hasUserNote = remainingText.isNotEmpty;
  final defaultNote = txType == TransactionType.income
      ? 'Pemasukan'
      : 'Pengeluaran';
  final cleanedNote = hasUserNote
      ? _capitalizeFirst(remainingText)
      : defaultNote;
  final note = cleanedNote.length > 80
      ? cleanedNote.substring(0, 80)
      : cleanedNote;
  final phraseCandidate = hasUserNote
      ? extractOverridePhrase(remainingText)
      : '';

  return ParseSuccess(
    type: txType,
    amount: candidate.value,
    note: note,
    categoryId: categoryId,
    date: targetDate,
    phraseCandidate: phraseCandidate,
    hasUserNote: hasUserNote,
  );
}

QuickAddDraft extractQuickAddDraft(
  String input, {
  required String today,
  required List<CategoryRecord> categories,
  List<KeywordOverrideRecord> overrides = const [],
  String? openingDate,
  TransactionType? manualType,
  String? manualCategoryId,
}) {
  final parsed = parseQuickAdd(
    input,
    today: today,
    categories: categories,
    openingDate: openingDate,
    overrides: overrides,
  );

  if (parsed is ParseSuccess) {
    final effectiveType = manualType ?? parsed.type;
    final targetKind = effectiveType == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final isManualCatValid = manualCategoryId != null &&
        categories.any(
          (c) =>
              c.id == manualCategoryId &&
              c.kind == targetKind &&
              !c.isSystem,
        );
    final effectiveCategoryId = isManualCatValid
        ? manualCategoryId
        : (effectiveType != parsed.type
              ? matchCategoryForType(
                  parsed.hasUserNote ? parsed.note : '',
                  effectiveType,
                  categories,
                )
              : parsed.categoryId);

    return QuickAddDraft(
      note: parsed.hasUserNote ? parsed.note : '',
      amount: parsed.amount,
      type: effectiveType,
      categoryId: effectiveCategoryId,
      date: parsed.date,
    );
  }

  final trimmed = input.trim();
  final note = trimmed.length > 80 ? trimmed.substring(0, 80) : trimmed;
  final effectiveType = manualType ?? TransactionType.expense;
  final targetKind = effectiveType == TransactionType.income
      ? CategoryKind.income
      : CategoryKind.expense;
  final isManualCatValid = manualCategoryId != null &&
      categories.any(
        (c) =>
            c.id == manualCategoryId &&
            c.kind == targetKind &&
            !c.isSystem,
      );

  return QuickAddDraft(
    note: note,
    amount: null,
    type: effectiveType,
    categoryId: isManualCatValid ? manualCategoryId : null,
    date: today,
  );
}
