import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tanggaltua/theme/app_theme.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  for (final entry in [
    (name: 'light', colors: AppColors.light),
    (name: 'dark', colors: AppColors.dark),
  ]) {
    test('${entry.name} chart colors meet >= 3:1 vs surface', () {
      expect(entry.colors.chartColors.length, 9);
      for (var i = 0; i < entry.colors.chartColors.length; i++) {
        final ratio = _contrastRatio(
          entry.colors.chartColors[i],
          entry.colors.surface,
        );
        expect(
          ratio,
          greaterThanOrEqualTo(3.0),
          reason: '${entry.name} chart-${i + 1} contrast=$ratio',
        );
      }
    });

    test('${entry.name} budget status colors meet >= 4.5:1 text contrast', () {
      expect(
        _contrastRatio(entry.colors.statusHampir, entry.colors.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(entry.colors.statusHampir, entry.colors.statusHampirBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(entry.colors.warmInk, entry.colors.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(entry.colors.warmInk, entry.colors.statusHabisBg),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  test('chartColorForCategory maps fixed ids and hashes custom ids consistently', () {
    expect(
      AppColors.light.chartColorForCategory('cat-makan'),
      AppColors.light.chartColors[0],
    );
    expect(
      AppColors.light.chartColorForCategory('cat-lainnya-expense'),
      AppColors.light.chartColors[8],
    );
    final customA = AppColors.dark.chartColorForCategory('cat-custom-xyz');
    final customB = AppColors.dark.chartColorForCategory('cat-custom-xyz');
    expect(customA, customB);
    expect(AppColors.dark.chartColors, contains(customA));
  });
}
