import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/parser/keyword_overrides.dart';
import 'package:tanggaltua/domain/parser/keywords.dart';
import 'package:tanggaltua/domain/parser/parse_quick_add.dart';

const _today = '2026-11-18';

void main() {
  group('keyword overrides', () {
    test('extractOverridePhrase strips stopwords and pure numbers', () {
      expect(
        extractOverridePhrase('beli kopi susu di mall'),
        'kopi susu mall',
      );
      expect(extractOverridePhrase('bakso 2 porsi'), 'bakso');
      expect(extractOverridePhrase('beli di'), '');
      expect(extractOverridePhrase('  makan   sama teman tadi pagi '), 'makan teman');
    });

    test('whole-word boundary prevents partial substring matches', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'kopi',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
      ];
      expect(matchKeywordOverride('es kopi', overrides)?.phrase, 'kopi');
      expect(matchKeywordOverride('fotokopi modul', overrides), isNull);
    });

    test('prefers longest phrase match, then most recent updatedAt', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'kopi',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-20T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'kopi susu',
          type: TransactionType.expense,
          categoryId: 'cat-belanja',
          updatedAt: '2026-11-01T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'susu',
          type: TransactionType.expense,
          categoryId: 'cat-hiburan',
          updatedAt: '2026-11-21T10:00:00Z',
        ),
      ];

      expect(
        matchKeywordOverride('kopi susu hangat', overrides)?.categoryId,
        'cat-belanja',
      );
      // Equal-length tie when not adjacent after stopword stripping:
      // "susu" (Nov 21) beats "kopi" (Nov 20).
      expect(
        matchKeywordOverride('kopi hangat susu', overrides)?.categoryId,
        'cat-hiburan',
      );
      // Stopword stripped ("dan") allows longer phrase "kopi susu" to match.
      expect(
        matchKeywordOverride('kopi dan susu', overrides)?.categoryId,
        'cat-belanja',
      );
    });

    test('override beats built-in keywords and type rules, except explicit plus', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'kopi',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'ojol',
          type: TransactionType.income,
          categoryId: 'cat-gaji-freelance',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
      ];

      final kopiRes = parseQuickAdd(
        'kopi 18rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(kopiRes.type, TransactionType.expense);
      expect(kopiRes.categoryId, 'cat-makan');
      expect(kopiRes.phraseCandidate, 'kopi');
      expect(kopiRes.hasUserNote, isTrue);

      final ojolRes = parseQuickAdd(
        'ojol 50rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(ojolRes.type, TransactionType.income);
      expect(ojolRes.categoryId, 'cat-gaji-freelance');

      final plusRes = parseQuickAdd(
        '+50rb kopi',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(plusRes.type, TransactionType.income);
      expect(plusRes.categoryId, 'cat-lainnya-income');
    });

    test('bare amount has empty phraseCandidate and false hasUserNote', () {
      final res = parseQuickAdd(
        '20rb',
        today: _today,
        categories: allDefaultCategories,
      ) as ParseSuccess;
      expect(res.phraseCandidate, '');
      expect(res.hasUserNote, isFalse);
      expect(res.note, 'Pengeluaran');
    });

    test('ignores overrides pointing to deleted or system categories', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'kopi',
          type: TransactionType.expense,
          categoryId: 'cat-deleted',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'es teh',
          type: TransactionType.expense,
          categoryId: systemCategorySavingId,
          updatedAt: '2026-11-18T10:00:00Z',
        ),
      ];
      final kopi = parseQuickAdd(
        'kopi 15rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(kopi.categoryId, 'cat-jajan');

      final teh = parseQuickAdd(
        'es teh 5rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(teh.categoryId, 'cat-jajan');
    });

    test('extractQuickAddDraft carries full, partial, and manual overrides', () {
      final fullDraft = extractQuickAddDraft(
        'matcha 22rb',
        today: _today,
        categories: allDefaultCategories,
        manualType: TransactionType.income,
        manualCategoryId: 'cat-gaji-freelance',
      );
      expect(fullDraft.note, 'Matcha');
      expect(fullDraft.amount, 22000);
      expect(fullDraft.type, TransactionType.income);
      expect(fullDraft.categoryId, 'cat-gaji-freelance');

      final bareDraft = extractQuickAddDraft(
        '22rb',
        today: _today,
        categories: allDefaultCategories,
      );
      expect(bareDraft.note, '');
      expect(bareDraft.amount, 22000);

      final partialDraft = extractQuickAddDraft(
        'matcha',
        today: _today,
        categories: allDefaultCategories,
        manualType: TransactionType.expense,
        manualCategoryId: 'cat-jajan',
      );
      expect(partialDraft.note, 'matcha');
      expect(partialDraft.amount, isNull);
      expect(partialDraft.type, TransactionType.expense);
      expect(partialDraft.categoryId, 'cat-jajan');
    });

    test('4-tier relaxed matching: exact > built-in > relaxed subset > Lainnya', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'matcha mall',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'kopi mall',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-19T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'kopi',
          type: TransactionType.expense,
          categoryId: 'cat-belanja',
          updatedAt: '2026-11-17T10:00:00Z',
        ),
      ];

      // Tier 3 matches when every meaningful input word is in stored phrase.
      final beliMatcha = parseQuickAdd(
        'beli matcha 20rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(beliMatcha.type, TransactionType.expense);
      expect(beliMatcha.categoryId, 'cat-makan');

      // "parkir mall" contains "parkir" (Tier 2 Transport) and does not match "matcha mall".
      final parkirMall = parseQuickAdd(
        'parkir mall 5rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(parkirMall.categoryId, 'cat-transport');

      // Extra meaningful word ("stiker") not in "matcha mall" falls to Tier 4 Lainnya.
      final stikerMall = parseQuickAdd(
        'stiker mall 10rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(stikerMall.categoryId, 'cat-lainnya-expense');

      // Tier 2 beats Tier 3 (without exact "kopi" override).
      final kopiTier2 = parseQuickAdd(
        'kopi 15rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: [overrides[1]],
      ) as ParseSuccess;
      expect(kopiTier2.categoryId, 'cat-jajan');

      // Tier 1 still beats Tier 2.
      final kopiTier1 = parseQuickAdd(
        'kopi 15rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(kopiTier1.categoryId, 'cat-belanja');

      // Whole-word safety in Tier 3: "mat" must NOT match "matcha mall".
      final mat = parseQuickAdd(
        'mat 10rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(mat.categoryId, 'cat-lainnya-expense');
    });

    test('multiple Tier 3 matches break ties by newest updatedAt', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'matcha mall',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'matcha kampus',
          type: TransactionType.expense,
          categoryId: 'cat-belanja',
          updatedAt: '2026-11-20T10:00:00Z',
        ),
      ];
      final res = parseQuickAdd(
        'beli matcha 20rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(res.categoryId, 'cat-belanja');
    });

    test('explicit plus and built-in income are not hijacked by expense Tier 3 overrides', () {
      const overrides = [
        KeywordOverrideRecord(
          phrase: 'cashback promo',
          type: TransactionType.expense,
          categoryId: 'cat-belanja',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'hadiah ulang tahun',
          type: TransactionType.income,
          categoryId: 'cat-beasiswa',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
        KeywordOverrideRecord(
          phrase: 'matcha mall',
          type: TransactionType.expense,
          categoryId: 'cat-makan',
          updatedAt: '2026-11-18T10:00:00Z',
        ),
      ];

      final cashback = parseQuickAdd(
        'cashback 15rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(cashback.type, TransactionType.income);
      expect(cashback.categoryId, 'cat-lainnya-income');

      final hadiah = parseQuickAdd(
        'hadiah 50rb',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(hadiah.type, TransactionType.income);
      expect(hadiah.categoryId, 'cat-beasiswa');

      final plusMatcha = parseQuickAdd(
        '+25rb matcha',
        today: _today,
        categories: allDefaultCategories,
        overrides: overrides,
      ) as ParseSuccess;
      expect(plusMatcha.type, TransactionType.income);
      expect(plusMatcha.categoryId, 'cat-lainnya-income');
    });
  });
}
