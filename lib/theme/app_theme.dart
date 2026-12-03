import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color primaryBlue = Color(0xFF1E3A8A);
  static const Color secondaryBlue = Color(0xFF3B82F6);
  static const Color accentGold = Color(0xFFD97706);
  static const Color lightGold = Color(0xFFFBBF24);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceGray = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF111827);
  static const Color textGray = Color(0xFF6B7280);
  static const Color successGreen = Color(0xFF10B981);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color darkSurface = Color(0xFF1F2937);

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    primaryColor: primaryBlue,
    colorScheme: const ColorScheme.light(
      primary: primaryBlue,
      secondary: secondaryBlue,
      surface: surfaceWhite,
      error: errorRed,
      onPrimary: surfaceWhite,
      onSecondary: surfaceWhite,
      onSurface: textDark,
    ),
    scaffoldBackgroundColor: surfaceGray,
    cardTheme: const CardThemeData(
      elevation: 2,
      shadowColor: Color(0x1A000000),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryBlue,
        foregroundColor: surfaceWhite,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryBlue,
        side: const BorderSide(color: primaryBlue),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceWhite,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryBlue, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: errorRed),
      ),
    ),
    textTheme: const TextTheme(
      displayLarge:
          TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: textDark),
      displayMedium:
          TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: textDark),
      headlineLarge:
          TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textDark),
      headlineMedium:
          TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textDark),
      titleLarge:
          TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: textDark),
      bodyLarge: TextStyle(fontSize: 16, color: textDark),
      bodyMedium: TextStyle(fontSize: 14, color: textDark),
      labelLarge:
          TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: textGray),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFE5E7EB)),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    primaryColor: secondaryBlue,
    colorScheme: const ColorScheme.dark(
      primary: secondaryBlue,
      secondary: primaryBlue,
      surface: darkSurface,
      error: errorRed,
      onPrimary: surfaceWhite,
      onSecondary: surfaceWhite,
      onSurface: surfaceWhite,
    ),
    scaffoldBackgroundColor: const Color(0xFF111827),
    cardTheme: const CardThemeData(
      elevation: 2,
      shadowColor: Color(0x3A000000),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16))),
      color: darkSurface,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: secondaryBlue,
        foregroundColor: surfaceWhite,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: secondaryBlue,
        side: const BorderSide(color: secondaryBlue),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF1F2937),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: secondaryBlue, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: errorRed),
      ),
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
          fontSize: 32, fontWeight: FontWeight.bold, color: surfaceWhite),
      displayMedium: TextStyle(
          fontSize: 28, fontWeight: FontWeight.bold, color: surfaceWhite),
      headlineLarge: TextStyle(
          fontSize: 24, fontWeight: FontWeight.bold, color: surfaceWhite),
      headlineMedium: TextStyle(
          fontSize: 20, fontWeight: FontWeight.bold, color: surfaceWhite),
      titleLarge: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w600, color: surfaceWhite),
      bodyLarge: TextStyle(fontSize: 16, color: surfaceWhite),
      bodyMedium: TextStyle(fontSize: 14, color: Color(0xFFE5E7EB)),
      labelLarge: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF9CA3AF)),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF374151)),
  );
}
