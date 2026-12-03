import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

void main() {
  group('AppTheme', () {
    test('color constants are defined', () {
      expect(AppTheme.primaryBlue, const Color(0xFF1E3A8A));
      expect(AppTheme.secondaryBlue, const Color(0xFF3B82F6));
      expect(AppTheme.accentGold, const Color(0xFFD97706));
      expect(AppTheme.lightGold, const Color(0xFFFBBF24));
      expect(AppTheme.surfaceWhite, const Color(0xFFFFFFFF));
      expect(AppTheme.surfaceGray, const Color(0xFFF3F4F6));
      expect(AppTheme.textDark, const Color(0xFF111827));
      expect(AppTheme.textGray, const Color(0xFF6B7280));
      expect(AppTheme.successGreen, const Color(0xFF10B981));
      expect(AppTheme.errorRed, const Color(0xFFEF4444));
      expect(AppTheme.darkSurface, const Color(0xFF1F2937));
    });

    test('lightTheme uses Material 3', () {
      expect(AppTheme.lightTheme.useMaterial3, true);
    });

    test('lightTheme has correct brightness', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
    });

    test('lightTheme has correct primary color', () {
      expect(AppTheme.lightTheme.primaryColor, AppTheme.primaryBlue);
    });

    test('lightTheme has correct scaffold background', () {
      expect(AppTheme.lightTheme.scaffoldBackgroundColor, AppTheme.surfaceGray);
    });

    test('lightTheme colorScheme is light', () {
      expect(AppTheme.lightTheme.colorScheme.brightness, Brightness.light);
      expect(AppTheme.lightTheme.colorScheme.primary, AppTheme.primaryBlue);
      expect(AppTheme.lightTheme.colorScheme.secondary, AppTheme.secondaryBlue);
      expect(AppTheme.lightTheme.colorScheme.error, AppTheme.errorRed);
    });

    test('lightTheme has card theme with elevation', () {
      expect(AppTheme.lightTheme.cardTheme.elevation, 2);
    });

    test('lightTheme has text theme', () {
      expect(AppTheme.lightTheme.textTheme.displayLarge, isNotNull);
      expect(AppTheme.lightTheme.textTheme.headlineLarge, isNotNull);
      expect(AppTheme.lightTheme.textTheme.bodyLarge, isNotNull);
    });

    test('darkTheme uses Material 3', () {
      expect(AppTheme.darkTheme.useMaterial3, true);
    });

    test('darkTheme has correct brightness', () {
      expect(AppTheme.darkTheme.brightness, Brightness.dark);
    });

    test('darkTheme has correct primary color', () {
      expect(AppTheme.darkTheme.primaryColor, AppTheme.secondaryBlue);
    });

    test('darkTheme has correct scaffold background', () {
      expect(
          AppTheme.darkTheme.scaffoldBackgroundColor, const Color(0xFF111827));
    });

    test('darkTheme colorScheme is dark', () {
      expect(AppTheme.darkTheme.colorScheme.brightness, Brightness.dark);
      expect(AppTheme.darkTheme.colorScheme.primary, AppTheme.secondaryBlue);
    });

    test('darkTheme card has dark surface color', () {
      expect(AppTheme.darkTheme.cardTheme.color, AppTheme.darkSurface);
    });

    test('lightTheme has input decoration theme', () {
      final inputTheme = AppTheme.lightTheme.inputDecorationTheme;
      expect(inputTheme.filled, true);
    });

    test('darkTheme has input decoration theme', () {
      final inputTheme = AppTheme.darkTheme.inputDecorationTheme;
      expect(inputTheme.filled, true);
    });

    test('lightTheme has divider theme', () {
      expect(AppTheme.lightTheme.dividerTheme.color, const Color(0xFFE5E7EB));
    });

    test('darkTheme has divider theme', () {
      expect(AppTheme.darkTheme.dividerTheme.color, const Color(0xFF374151));
    });
  });
}
