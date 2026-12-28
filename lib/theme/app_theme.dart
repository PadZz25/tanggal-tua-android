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
    required this.heroBg,
    required this.heroInk,
    required this.heroMuted,
    required this.heroTrack,
    required this.heroChip,
    required this.tones,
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
  final Color heroBg;
  final Color heroInk;
  final Color heroMuted;
  final Color heroTrack;
  final Color heroChip;
  final Map<String, CategoryToneColors> tones;

  CategoryToneColors toneFor(String name) =>
      tones[name] ?? tones['lainnya']!;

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
    heroBg: Color(0xFF2B3A8C),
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
    heroBg: Color(0xFF282A3B),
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
    Color? heroBg,
    Color? heroInk,
    Color? heroMuted,
    Color? heroTrack,
    Color? heroChip,
    Map<String, CategoryToneColors>? tones,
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
      heroBg: heroBg ?? this.heroBg,
      heroInk: heroInk ?? this.heroInk,
      heroMuted: heroMuted ?? this.heroMuted,
      heroTrack: heroTrack ?? this.heroTrack,
      heroChip: heroChip ?? this.heroChip,
      tones: tones ?? this.tones,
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
      heroBg: Color.lerp(heroBg, other.heroBg, t)!,
      heroInk: Color.lerp(heroInk, other.heroInk, t)!,
      heroMuted: Color.lerp(heroMuted, other.heroMuted, t)!,
      heroTrack: Color.lerp(heroTrack, other.heroTrack, t)!,
      heroChip: Color.lerp(heroChip, other.heroChip, t)!,
      tones: t < 0.5 ? tones : other.tones,
    );
  }
}

extension AppColorsBuildContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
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
    scaffoldBackgroundColor: colors.bg,
    colorScheme: colorScheme,
    extensions: [colors],
    dividerColor: colors.borderSoft,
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
      surfaceTintColor: Colors.transparent,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? colors.primary : colors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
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
