import '../models.dart';

const Set<String> overrideStopwords = {
  'beli',
  'bayar',
  'buat',
  'untuk',
  'utk',
  'di',
  'ke',
  'dari',
  'yang',
  'yg',
  'sama',
  'sm',
  'pakai',
  'pake',
  'tadi',
  'hari',
  'ini',
  'kemarin',
  'pagi',
  'siang',
  'sore',
  'malam',
  'malem',
  'dan',
  'atau',
  'dengan',
  'dgn',
  'lagi',
  'lg',
  'baru',
  'sudah',
  'udah',
  'uang',
  'duit',
  'biaya',
  'ongkos',
  'porsi',
  'buah',
  'pcs',
  'kali',
  'x',
  'via',
  'lewat',
};

final RegExp _pureNumberRegex = RegExp(r'^\d+(?:[.,]\d+)?$');

String normalizeMatchingText(String text) {
  return text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s.,]+', unicode: true), ' ')
      .replaceAll(RegExp(r'(?<!\d)[.,]|[.,](?!\d)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

bool _containsWholePhrase(String haystack, String phrase) {
  final pattern = RegExp(
    '(?:^|\\s)${RegExp.escape(phrase)}(?=\\s|\$)',
    caseSensitive: false,
  );
  return pattern.hasMatch(haystack);
}

String extractOverridePhrase(String text) {
  final normalized = normalizeMatchingText(text);
  if (normalized.isEmpty) return '';
  final kept = normalized
      .split(' ')
      .where((w) => w.isNotEmpty && !overrideStopwords.contains(w))
      .where((w) => !_pureNumberRegex.hasMatch(w))
      .toList();
  if (kept.isEmpty) return '';
  final joined = kept.join(' ');
  return joined.length > 80 ? joined.substring(0, 80).trim() : joined;
}

KeywordOverrideRecord? matchKeywordOverride(
  String noteWithoutAmount,
  Iterable<KeywordOverrideRecord> overrides, {
  Set<String>? validExpenseCategoryIds,
  Set<String>? validIncomeCategoryIds,
}) {
  final rawNorm = normalizeMatchingText(noteWithoutAmount);
  final strippedNorm = extractOverridePhrase(noteWithoutAmount);
  if (rawNorm.isEmpty && strippedNorm.isEmpty) return null;

  KeywordOverrideRecord? best;
  var bestLen = -1;

  for (final record in overrides) {
    if (record.type != TransactionType.expense &&
        record.type != TransactionType.income) {
      continue;
    }
    final validIds = record.type == TransactionType.income
        ? validIncomeCategoryIds
        : validExpenseCategoryIds;
    if (validIds != null && !validIds.contains(record.categoryId)) {
      continue;
    }
    final phrase = normalizeMatchingText(record.phrase);
    if (phrase.isEmpty) continue;

    final matchesRaw = rawNorm.isNotEmpty && _containsWholePhrase(rawNorm, phrase);
    final matchesStripped =
        strippedNorm.isNotEmpty && _containsWholePhrase(strippedNorm, phrase);
    if (!matchesRaw && !matchesStripped) continue;

    final len = phrase.length;
    if (best == null ||
        len > bestLen ||
        (len == bestLen && record.updatedAt.compareTo(best.updatedAt) > 0)) {
      best = record;
      bestLen = len;
    }
  }

  return best;
}

/// Tier-3 relaxed matcher: matches when every meaningful word of the input
/// appears in the stored override phrase. Ties break by latest updatedAt.
KeywordOverrideRecord? matchRelaxedKeywordOverride(
  String noteWithoutAmount,
  Iterable<KeywordOverrideRecord> overrides, {
  Set<String>? validExpenseCategoryIds,
  Set<String>? validIncomeCategoryIds,
  TransactionType? requiredType,
}) {
  final inputPhrase = extractOverridePhrase(noteWithoutAmount);
  if (inputPhrase.isEmpty) return null;
  final inputWords = inputPhrase.split(' ').where((w) => w.isNotEmpty).toSet();
  if (inputWords.isEmpty) return null;

  KeywordOverrideRecord? best;
  for (final record in overrides) {
    if (record.type != TransactionType.expense &&
        record.type != TransactionType.income) {
      continue;
    }
    if (requiredType != null && record.type != requiredType) {
      continue;
    }
    final validIds = record.type == TransactionType.income
        ? validIncomeCategoryIds
        : validExpenseCategoryIds;
    if (validIds != null && !validIds.contains(record.categoryId)) {
      continue;
    }
    final overrideWords = <String>{
      ...normalizeMatchingText(record.phrase).split(' '),
      ...extractOverridePhrase(record.phrase).split(' '),
    }..removeWhere((w) => w.isEmpty);
    if (overrideWords.isEmpty) continue;
    if (!inputWords.every(overrideWords.contains)) continue;

    if (best == null || record.updatedAt.compareTo(best.updatedAt) > 0) {
      best = record;
    }
  }

  return best;
}
