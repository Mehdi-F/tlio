import 'package:flutter/material.dart';

/// The colours of a library: a plain wall, wooden shelves, and the green of
/// reading lamps. Everything bright comes from the books.
class AppColors {
  AppColors._();

  // Dark theme, and the yearly recap, which is always dark.
  static const background = Color(0xFF1C2227);
  static const deep = Color(0xFF12171B);
  static const surface = Color(0xFF262E34);
  static const surfaceVariant = Color(0xFF3B454C);
  static const accent = Color(0xFF6CCDB2);
  static const onAccent = Color(0xFF0C211B);

  /// The other reader, next to oneself in the accent.
  static const other = Color(0xFFF0926F);
  static const textPrimary = Color(0xFFEEF1F2);
  static const textSecondary = Color(0xFFA5B0B7);

  // Light theme
  static const lightBackground = Color(0xFFDDE3E5);
  static const lightDeep = Color(0xFFC6CFD2);
  static const lightSurface = Color(0xFFF3F6F6);
  static const lightSurfaceVariant = Color(0xFFB4BFC4);
  static const lightAccent = Color(0xFF1F6B5A);
  static const lightOnAccent = Color(0xFFFFFFFF);
  static const lightOther = Color(0xFF9E3B26);
  static const lightTextPrimary = Color(0xFF1B2126);
  static const lightTextSecondary = Color(0xFF4F5B62);
}

/// Titles, figures and labels.
const displayFont = 'BarlowCondensed';

TextStyle displayStyle(double size, {Color? color, double height = 1.05}) =>
    TextStyle(fontFamily: displayFont, fontWeight: FontWeight.w800, fontSize: size, height: height, color: color);

/// AppColors' fields are fixed dark-mode values by themselves — widgets that
/// referenced them directly stayed dark even when the user picked light
/// theme. These getters resolve the right variant from the active
/// [Theme], the same way [buildAppTheme] already does for Material's own
/// widgets (AppBar, Chip, etc).
extension AppColorsContext on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  /// The wall behind the shelves.
  Color get colorBackground => isDarkMode ? AppColors.background : AppColors.lightBackground;

  /// The wall in the shadow of a shelf.
  Color get colorDeep => isDarkMode ? AppColors.deep : AppColors.lightDeep;
  Color get colorSurface => isDarkMode ? AppColors.surface : AppColors.lightSurface;
  Color get colorSurfaceVariant => isDarkMode ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant;
  Color get colorAccent => isDarkMode ? AppColors.accent : AppColors.lightAccent;
  Color get colorOnAccent => isDarkMode ? AppColors.onAccent : AppColors.lightOnAccent;
  Color get colorOther => isDarkMode ? AppColors.other : AppColors.lightOther;
  Color get colorTextPrimary => isDarkMode ? AppColors.textPrimary : AppColors.lightTextPrimary;
  Color get colorTextSecondary => isDarkMode ? AppColors.textSecondary : AppColors.lightTextSecondary;
}

ThemeData buildAppTheme({bool isDark = true}) {
  final bg = isDark ? AppColors.background : AppColors.lightBackground;
  final surface = isDark ? AppColors.surface : AppColors.lightSurface;
  final line = isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant;
  final accent = isDark ? AppColors.accent : AppColors.lightAccent;
  final onAccent = isDark ? AppColors.onAccent : AppColors.lightOnAccent;
  final textPrimary = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
  final textSecondary = isDark ? AppColors.textSecondary : AppColors.lightTextSecondary;
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  const buttonText = TextStyle(fontFamily: 'Barlow', fontWeight: FontWeight.w600, fontSize: 15);

  final base = ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: onAccent,
      surface: surface,
      onSurface: textPrimary,
    ),
    scaffoldBackgroundColor: bg,
    // Bundled: downloaded at runtime, text first showed in another font.
    fontFamily: 'Barlow',
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: textPrimary, displayColor: textPrimary),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: displayStyle(24, color: textPrimary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: displayStyle(23, color: textPrimary),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: textPrimary,
      contentTextStyle: buttonText.copyWith(color: bg),
      // The other theme's accent: the bar is light in the dark and dark in
      // the light.
      actionTextColor: isDark ? AppColors.lightAccent : AppColors.accent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    listTileTheme: ListTileThemeData(textColor: textPrimary, iconColor: textSecondary),
    dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    inputDecorationTheme: InputDecorationTheme(hintStyle: TextStyle(color: textSecondary)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
        minimumSize: const Size(64, 48),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: textPrimary,
        backgroundColor: surface,
        minimumSize: const Size(48, 48),
        side: BorderSide(color: line),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent, minimumSize: const Size(48, 48), textStyle: buttonText),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surface,
      selectedColor: accent,
      labelStyle: buttonText.copyWith(color: textPrimary),
      secondaryLabelStyle: buttonText.copyWith(color: onAccent),
      side: BorderSide(color: line),
    ),
  );
}
