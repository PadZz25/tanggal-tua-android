import 'package:flutter_test/flutter_test.dart';
import 'package:tanggaltua/domain/models.dart';
import 'package:tanggaltua/domain/parser/keywords.dart';
import 'package:tanggaltua/domain/parser/parse_quick_add.dart';

const _today = '2026-11-18';
const _yesterday = '2026-11-17';

String _catId(String name, [CategoryKind kind = CategoryKind.expense]) {
  return defaultCategories
      .firstWhere(
        (c) => c.name.toLowerCase() == name.toLowerCase() && c.kind == kind,
      )
      .id;
}

void _expectOk(
  String input, {
  required TransactionType type,
  required int amount,
  required String note,
  required String categoryId,
  String date = _today,
  List<CategoryRecord> categories = defaultCategories,
  String? openingDate,
}) {
  final res = parseQuickAdd(
    input,
    today: _today,
    categories: categories,
    openingDate: openingDate,
  );
  expect(res, isA<ParseSuccess>(), reason: 'Expected success for "$input"');
  final ok = res as ParseSuccess;
  expect(ok.type, type, reason: 'type for "$input"');
  expect(ok.amount, amount, reason: 'amount for "$input"');
  expect(ok.note, note, reason: 'note for "$input"');
  expect(ok.categoryId, categoryId, reason: 'categoryId for "$input"');
  expect(ok.date, date, reason: 'date for "$input"');
}

void _expectErr(
  String input,
  ParseErrorCode expectedError, {
  String? openingDate,
}) {
  final res = parseQuickAdd(
    input,
    today: _today,
    categories: defaultCategories,
    openingDate: openingDate,
  );
  expect(res, isA<ParseFailure>(), reason: 'Expected failure for "$input"');
  expect((res as ParseFailure).error, expectedError, reason: 'error for "$input"');
}

void main() {
  group('parseQuickAdd domain contract (SPEC 6.5 & 5-tier priority)', () {
    test('expense shorthand, separators, portion ignoring, and bare amounts', () {
      _expectOk('kopi 18rb', type: TransactionType.expense, amount: 18000, note: 'Kopi', categoryId: _catId('Jajan'));
      _expectOk('kopi susu 18.000', type: TransactionType.expense, amount: 18000, note: 'Kopi susu', categoryId: _catId('Jajan'));
      _expectOk('makan siang 15k', type: TransactionType.expense, amount: 15000, note: 'Makan siang', categoryId: _catId('Makan'));
      _expectOk('parkir 2rb', type: TransactionType.expense, amount: 2000, note: 'Parkir', categoryId: _catId('Transport'));
      _expectOk('bensin 20000', type: TransactionType.expense, amount: 20000, note: 'Bensin', categoryId: _catId('Transport'));
      _expectOk('nasi 10 rb', type: TransactionType.expense, amount: 10000, note: 'Nasi', categoryId: _catId('Makan'));
      _expectOk('rp 25.000 bakso', type: TransactionType.expense, amount: 25000, note: 'Bakso', categoryId: _catId('Makan'));
      _expectOk('bakso 2 porsi 20rb', type: TransactionType.expense, amount: 20000, note: 'Bakso 2 porsi', categoryId: _catId('Makan'));
      _expectOk('beli buku 1,5jt', type: TransactionType.expense, amount: 1500000, note: 'Beli buku', categoryId: _catId('Kuliah'));
      _expectOk('1.500', type: TransactionType.expense, amount: 1500, note: 'Pengeluaran', categoryId: _catId('Lainnya'));
      _expectOk('2,5rb', type: TransactionType.expense, amount: 2500, note: 'Pengeluaran', categoryId: _catId('Lainnya'));
      _expectOk('18rb', type: TransactionType.expense, amount: 18000, note: 'Pengeluaran', categoryId: _catId('Lainnya'));
      _expectOk('kopi 18rb kemarin', type: TransactionType.expense, amount: 18000, note: 'Kopi', categoryId: _catId('Jajan'), date: _yesterday);
    });

    test('5-tier income/expense priority rules', () {
      _expectOk('kiriman ortu 1,5jt', type: TransactionType.income, amount: 1500000, note: 'Kiriman ortu', categoryId: _catId('Kiriman ortu', CategoryKind.income));
      _expectOk('+500rb freelance', type: TransactionType.income, amount: 500000, note: 'Freelance', categoryId: _catId('Gaji/Freelance', CategoryKind.income));
      _expectOk('gajian 3jt', type: TransactionType.income, amount: 3000000, note: 'Gajian', categoryId: _catId('Gaji/Freelance', CategoryKind.income));
      _expectOk('dapat hadiah 100rb', type: TransactionType.income, amount: 100000, note: 'Dapat hadiah', categoryId: _catId('Lainnya', CategoryKind.income));
      _expectOk('cashback 15rb', type: TransactionType.income, amount: 15000, note: 'Cashback', categoryId: _catId('Lainnya', CategoryKind.income));
      _expectOk('+75rb jual buku', type: TransactionType.income, amount: 75000, note: 'Jual buku', categoryId: _catId('Lainnya', CategoryKind.income));
      _expectOk('transfer ke ortu 200rb', type: TransactionType.expense, amount: 200000, note: 'Transfer ke ortu', categoryId: _catId('Lainnya'));
      _expectOk('traktir teman 50rb', type: TransactionType.expense, amount: 50000, note: 'Traktir teman', categoryId: _catId('Lainnya'));
      _expectOk('diskon kopi 15rb', type: TransactionType.expense, amount: 15000, note: 'Diskon kopi', categoryId: _catId('Jajan'));
      _expectOk('dapat diskon makan 20rb', type: TransactionType.expense, amount: 20000, note: 'Dapat diskon makan', categoryId: _catId('Makan'));
      _expectOk('tiket masuk 25rb', type: TransactionType.expense, amount: 25000, note: 'Tiket masuk', categoryId: _catId('Lainnya'));
    });

    test('comma-grouped rp amounts and ambiguous rejection', () {
      _expectOk('rp 18,500 kopi', type: TransactionType.expense, amount: 18500, note: 'Kopi', categoryId: _catId('Jajan'));
      _expectOk('rp 1,500,000 gaji', type: TransactionType.income, amount: 1500000, note: 'Gaji', categoryId: _catId('Gaji/Freelance', CategoryKind.income));
      _expectErr('rp 18,5 kopi', ParseErrorCode.invalidAmount);
    });

    test('error cases and openingDate guard', () {
      _expectErr('   ', ParseErrorCode.empty);
      _expectErr('kopi', ParseErrorCode.noAmount);
      _expectErr('nasi 10', ParseErrorCode.noAmount);
      _expectErr('kopi 0', ParseErrorCode.noAmount);
      _expectErr('es teh 4rb dan parkir 2rb', ParseErrorCode.multipleAmounts);
      _expectErr('rumah 2000jt', ParseErrorCode.outOfRange);
      _expectErr('kopi 18rb kemarin', ParseErrorCode.beforeOpeningDate, openingDate: _today);
    });

    test('system categories are excluded from matching', () {
      _expectOk(
        'tabungan 50rb',
        type: TransactionType.expense,
        amount: 50000,
        note: 'Tabungan',
        categoryId: _catId('Lainnya'),
        categories: allDefaultCategories,
      );
    });
  });
}
