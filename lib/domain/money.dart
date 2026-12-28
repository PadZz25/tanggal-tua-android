import 'dart:math' as math;

const int minAmount = 1;
const int maxAmount = 1000000000;
const String minusSign = '\u2212';

bool isValidAmount(int amount) => amount >= minAmount && amount <= maxAmount;

String _groupThousands(int absValue) {
  final digits = absValue.toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(digits[i]);
  }
  return buf.toString();
}

String _formatDecimalComma(double value, int maxDecimals) {
  final factor = math.pow(10, maxDecimals);
  final rounded = (value * factor).round() / factor;
  var fixed = rounded.toStringAsFixed(maxDecimals);
  if (fixed.contains('.')) {
    fixed = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
  return fixed.replaceAll('.', ',');
}

String formatShort(int amount, {bool withPrefix = false}) {
  final isNegative = amount < 0;
  final abs = amount.abs();
  final sign = isNegative ? minusSign : '';

  if (abs < 1000) {
    return '${sign}Rp $abs';
  }

  final prefix = withPrefix ? 'Rp ' : '';
  if (abs >= 999950) {
    return '$sign$prefix${_formatDecimalComma(abs / 1000000, 2)}jt';
  }
  return '$sign$prefix${_formatDecimalComma(abs / 1000, 1)}rb';
}

String formatHeroShort(int amount) => formatShort(amount, withPrefix: true);

String formatFull(int amount) {
  final isNegative = amount < 0;
  final abs = amount.abs();
  final formatted = 'Rp ${_groupThousands(abs)}';
  return isNegative ? '$minusSign$formatted' : formatted;
}

String formatSpokenRupiah(int amount) {
  final isNegative = amount < 0;
  final abs = amount.abs();
  final prefix = isNegative ? 'minus ' : '';

  if (abs >= 1000000 && abs % 1000000 == 0) {
    return '$prefix${abs ~/ 1000000} juta rupiah';
  }
  if (abs >= 1000 && abs < 1000000 && abs % 1000 == 0) {
    return '$prefix${abs ~/ 1000} ribu rupiah';
  }
  return '$prefix${_groupThousands(abs)} rupiah';
}

int? parseNominalInput(String raw) {
  final cleaned = raw
      .trim()
      .toLowerCase()
      .replaceFirst(RegExp(r'^rp\s*'), '')
      .trim();
  if (cleaned.isEmpty) return null;

  final unitMatch = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*(rb|ribu|k|jt|juta)$',
  ).firstMatch(cleaned);
  if (unitMatch != null) {
    final num = double.tryParse(unitMatch.group(1)!.replaceAll(',', '.'));
    if (num == null || num.isNaN) return null;
    final unit = unitMatch.group(2)!;
    final mult = (unit == 'jt' || unit == 'juta') ? 1000000 : 1000;
    return (num * mult).round();
  }

  if (RegExp(r'^\d+$').hasMatch(cleaned)) {
    return int.tryParse(cleaned);
  }
  if (RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(cleaned)) {
    return int.tryParse(cleaned.replaceAll('.', ''));
  }
  return null;
}
