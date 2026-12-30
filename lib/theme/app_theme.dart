import 'package:material_ui/material_ui.dart';

@immutable
class CategoryToneColors {
  const CategoryToneColors({required this.bg, required this.ink});

  final Color bg;
  final Color ink;
}

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.border,
    required this.borderSoft,
    required this.borderControl,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.primaryTint,
    required this.onPrimary,
    required this.coin,
    required this.coinEdge,
    required this.coinInk,
    required this.warm,
    required this.warmInk,
    required this.warmGradientEnd,
    required this.statusHampir,
    required this.statusHampirBg,
    required this.statusHabisBg,
    required this.heroBg,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.heroBorder,
    required this.heroInk,
    required this.heroMuted,
    required this.heroTrack,
    required this.heroChip,
    required this.tones,
    required this.chartColors,
  });

  final Color bg;
  final Color surface;
  final Color border;
  final Color borderSoft;
  final Color borderControl;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color primaryTint;
  final Color onPrimary;
  final Color coin;
  final Color coinEdge;
  final Color coinInk;
  final Color warm;
  final Color warmInk;
  final Color warmGradientEnd;
  final Color statusHampir;
  final Color statusHampirBg;
  final Color statusHabisBg;
  final Color heroBg;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color? heroBorder;
  final Color heroInk;
  final Color heroMuted;
  final Color heroTrack;
  final Color heroChip;
  final Map<String, CategoryToneColors> tones;
  final List<Color> chartColors;

  static const _fixedChartIndex = <String, int>{
    'cat-makan': 0,
    'cat-jajan': 1,
    'cat-transport': 2,
    'cat-kosan': 3,
    'cat-paketan': 4,
    'cat-kuliah': 5,
    'cat-belanja': 6,
    'cat-hiburan': 7,
    'cat-lainnya-expense': 8,
  };

  CategoryToneColors toneFor(String name) =>
      tones[name] ?? tones['lainnya']!;

  Color chartColorForCategory(String categoryId) {
    final fixed = _fixedChartIndex[categoryId];
    if (fixed != null) return chartColors[fixed];
    var hash = 0;
    for (var i = 0; i < categoryId.length; i++) {
      hash = ((hash * 31) + categoryId.codeUnitAt(i)) & 0xffffffff;
    }
    return chartColors[hash % chartColors.length];
  }

  static const light = AppColors(
    bg: Color(0xFFFAF5EC),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE6DCCB),
    borderSoft: Color(0xFFF1E9DA),
    borderControl: Color(0xFF8C7D6E),
    ink: Color(0xFF231C16),
    muted: Color(0xFF6B5E52),
    primary: Color(0xFF2B3A8C),
    primaryTint: Color(0xFFE3E7FB),
    onPrimary: Color(0xFFFFFFFF),
    coin: Color(0xFFF2B33D),
    coinEdge: Color(0xFFC98A1B),
    coinInk: Color(0xFF231C16),
    warm: Color(0xFF9E3F27),
    warmInk: Color(0xFF9E3F27),
    warmGradientEnd: Color(0xFF9E3F27),
    statusHampir: Color(0xFF8A5200),
    statusHampirBg: Color(0xFFFEF0CC),
    statusHabisBg: Color(0xFFFDEAE4),
    heroBg: Color(0xFF2B3A8C),
    heroGradientStart: Color(0xFF2B3A8C),
    heroGradientEnd: Color(0xFF2B3A8C),
    heroBorder: null,
    heroInk: Color(0xFFFFFFFF),
    heroMuted: Color(0xD9FFFFFF),
    heroTrack: Color(0x38FFFFFF),
    heroChip: Color(0x29FFFFFF),
    tones: {
      'makan': CategoryToneColors(bg: Color(0xFFFDE7C2), ink: Color(0xFF7A4300)),
      'transport': CategoryToneColors(bg: Color(0xFFDDE2FA), ink: Color(0xFF2B3A8C)),
      'jajan': CategoryToneColors(bg: Color(0xFFEAD9C8), ink: Color(0xFF5A3A24)),
      'kosan': CategoryToneColors(bg: Color(0xFFD9EBDD), ink: Color(0xFF1F5A36)),
      'paketan': CategoryToneColors(bg: Color(0xFFE6DDF5), ink: Color(0xFF4B2E83)),
      'kuliah': CategoryToneColors(bg: Color(0xFFD8EEF2), ink: Color(0xFF17566B)),
      'belanja': CategoryToneColors(bg: Color(0xFFF6DADA), ink: Color(0xFF8A2F2F)),
      'hiburan': CategoryToneColors(bg: Color(0xFFFBE3EE), ink: Color(0xFF8A2A5B)),
      'lainnya': CategoryToneColors(bg: Color(0xFFECE6DC), ink: Color(0xFF5B5146)),
    },
    chartColors: [
      Color(0xFF2B3A8C),
      Color(0xFFB4690E),
      Color(0xFF1D5C3A),
      Color(0xFFC24E32),
      Color(0xFF52328C),
      Color(0xFF0F7A8A),
      Color(0xFF7E263D),
      Color(0xFF6E7216),
      Color(0xFF4A4540),
    ],
  );

  static const dark = AppColors(
    bg: Color(0xFF14110E),
    surface: Color(0xFF1E1A16),
    border: Color(0xFF2E2822),
    borderSoft: Color(0xFF2A241E),
    borderControl: Color(0xFF7A6E62),
    ink: Color(0xFFF6EFE4),
    muted: Color(0xFFB8AB9B),
    primary: Color(0xFFA9B4FF),
    primaryTint: Color(0xFF262C5E),
    onPrimary: Color(0xFF14110E),
    coin: Color(0xFFF5C04D),
    coinEdge: Color(0xFFC98A1B),
    coinInk: Color(0xFF231C16),
    warm: Color(0xFF9E3F27),
    warmInk: Color(0xFFF29B82),
    warmGradientEnd: Color(0xFF7B2E1B),
    statusHampir: Color(0xFFF5C04D),
    statusHampirBg: Color(0xFF3B2A12),
    statusHabisBg: Color(0xFF3D1F18),
    heroBg: Color(0xFF282A3B),
    heroGradientStart: Color(0xFF283264),
    heroGradientEnd: Color(0xFF1B1E33),
    heroBorder: Color(0x47A9B4FF),
    heroInk: Color(0xFFFFFFFF),
    heroMuted: Color(0xD9FFFFFF),
    heroTrack: Color(0x2EFFFFFF),
    heroChip: Color(0x1FFFFFFF),
    tones: {
      'makan': CategoryToneColors(bg: Color(0xFF3B2A12), ink: Color(0xFFF5C04D)),
      'transport': CategoryToneColors(bg: Color(0xFF262C5E), ink: Color(0xFFA9B4FF)),
      'jajan': CategoryToneColors(bg: Color(0xFF3A2B20), ink: Color(0xFFE3C2A0)),
      'kosan': CategoryToneColors(bg: Color(0xFF1A3324), ink: Color(0xFF8CE0A8)),
      'paketan': CategoryToneColors(bg: Color(0xFF2D2246), ink: Color(0xFFD4BFFF)),
      'kuliah': CategoryToneColors(bg: Color(0xFF18343E), ink: Color(0xFF89D9F2)),
      'belanja': CategoryToneColors(bg: Color(0xFF3D1F1F), ink: Color(0xFFF8A9A9)),
      'hiburan': CategoryToneColors(bg: Color(0xFF3D1D2E), ink: Color(0xFFF7A8D0)),
      'lainnya': CategoryToneColors(bg: Color(0xFF2E2923), ink: Color(0xFFD4C8B8)),
    },
    chartColors: [
      Color(0xFFA9B4FF),
      Color(0xFFD98E2B),
      Color(0xFF7CE0A3),
      Color(0xFFE07052),
      Color(0xFFCEB5FF),
      Color(0xFF4AB2C4),
      Color(0xFFFFA3BA),
      Color(0xFFA69B2E),
      Color(0xFFCBC0B2),
    ],
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? border,
    Color? borderSoft,
    Color? borderControl,
    Color? ink,
    Color? muted,
    Color? primary,
    Color? primaryTint,
    Color? onPrimary,
    Color? coin,
    Color? coinEdge,
    Color? coinInk,
    Color? warm,
    Color? warmInk,
    Color? warmGradientEnd,
    Color? statusHampir,
    Color? statusHampirBg,
    Color? statusHabisBg,
    Color? heroBg,
    Color? heroGradientStart,
    Color? heroGradientEnd,
    Color? heroBorder,
    Color? heroInk,
    Color? heroMuted,
    Color? heroTrack,
    Color? heroChip,
    Map<String, CategoryToneColors>? tones,
    List<Color>? chartColors,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      borderSoft: borderSoft ?? this.borderSoft,
      borderControl: borderControl ?? this.borderControl,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      primary: primary ?? this.primary,
      primaryTint: primaryTint ?? this.primaryTint,
      onPrimary: onPrimary ?? this.onPrimary,
      coin: coin ?? this.coin,
      coinEdge: coinEdge ?? this.coinEdge,
      coinInk: coinInk ?? this.coinInk,
      warm: warm ?? this.warm,
      warmInk: warmInk ?? this.warmInk,
      warmGradientEnd: warmGradientEnd ?? this.warmGradientEnd,
      statusHampir: statusHampir ?? this.statusHampir,
      statusHampirBg: statusHampirBg ?? this.statusHampirBg,
      statusHabisBg: statusHabisBg ?? this.statusHabisBg,
      heroBg: heroBg ?? this.heroBg,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      heroBorder: heroBorder ?? this.heroBorder,
      heroInk: heroInk ?? this.heroInk,
      heroMuted: heroMuted ?? this.heroMuted,
      heroTrack: heroTrack ?? this.heroTrack,
      heroChip: heroChip ?? this.heroChip,
      tones: tones ?? this.tones,
      chartColors: chartColors ?? this.chartColors,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSoft: Color.lerp(borderSoft, other.borderSoft, t)!,
      borderControl: Color.lerp(borderControl, other.borderControl, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      coin: Color.lerp(coin, other.coin, t)!,
      coinEdge: Color.lerp(coinEdge, other.coinEdge, t)!,
      coinInk: Color.lerp(coinInk, other.coinInk, t)!,
      warm: Color.lerp(warm, other.warm, t)!,
      warmInk: Color.lerp(warmInk, other.warmInk, t)!,
      warmGradientEnd: Color.lerp(warmGradientEnd, other.warmGradientEnd, t)!,
      statusHampir: Color.lerp(statusHampir, other.statusHampir, t)!,
      statusHampirBg: Color.lerp(statusHampirBg, other.statusHampirBg, t)!,
      statusHabisBg: Color.lerp(statusHabisBg, other.statusHabisBg, t)!,
      heroBg: Color.lerp(heroBg, other.heroBg, t)!,
      heroGradientStart: Color.lerp(
        heroGradientStart,
        other.heroGradientStart,
        t,
      )!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      heroBorder: Color.lerp(heroBorder, other.heroBorder, t),
      heroInk: Color.lerp(heroInk, other.heroInk, t)!,
      heroMuted: Color.lerp(heroMuted, other.heroMuted, t)!,
      heroTrack: Color.lerp(heroTrack, other.heroTrack, t)!,
      heroChip: Color.lerp(heroChip, other.heroChip, t)!,
      tones: t < 0.5 ? tones : other.tones,
      chartColors: t < 0.5 ? chartColors : other.chartColors,
    );
  }
}

extension AppColorsBuildContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}

final ThemeData appLightTheme = buildAppTheme(Brightness.light);
final ThemeData appDarkTheme = buildAppTheme(Brightness.dark);

AnimationStyle sheetAnimationStyleFor(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return AnimationStyle.noAnimation;
  }
  return const AnimationStyle(
    duration: Duration(milliseconds: 200),
    reverseDuration: Duration(milliseconds: 160),
  );
}

ThemeData buildAppTheme(Brightness brightness) {
  final colors = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: colors.primary,
    onPrimary: colors.onPrimary,
    secondary: colors.coin,
    onSecondary: colors.coinInk,
    error: colors.warm,
    onError: Colors.white,
    surface: colors.surface,
    onSurface: colors.ink,
    outline: colors.borderControl,
    outlineVariant: colors.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'PlusJakartaSans',
    // Avoid compiling/running the ink_sparkle fragment shader on low-end GPUs.
    splashFactory: InkRipple.splashFactory,
    scaffoldBackgroundColor: colors.bg,
    colorScheme: colorScheme,
    extensions: [colors],
    dividerColor: colors.borderSoft,
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.bg,
      foregroundColor: colors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.borderControl),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.borderControl),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      hintStyle: TextStyle(color: colors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        side: BorderSide(color: colors.borderControl),
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryTint,
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 11,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
          color: selected ? colors.primary : colors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 19,
          color: selected ? colors.primary : colors.muted,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.ink,
      contentTextStyle: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.bg,
      ),
      actionTextColor: colors.coin,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
