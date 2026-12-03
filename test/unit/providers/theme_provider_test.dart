import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/services/secure_storage.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import '../../helpers/mock_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeProvider', () {
    setUp(() {
      setupMockSecureStorage();
    });

    test('initial theme mode is system', () {
      final provider = ThemeProvider();
      expect(provider.themeMode, ThemeMode.system);
    });

    test('lightTheme returns AppTheme light theme', () {
      final provider = ThemeProvider();
      expect(provider.lightTheme, AppTheme.lightTheme);
      expect(provider.lightTheme.brightness, Brightness.light);
    });

    test('darkTheme returns AppTheme dark theme', () {
      final provider = ThemeProvider();
      expect(provider.darkTheme, AppTheme.darkTheme);
      expect(provider.darkTheme.brightness, Brightness.dark);
    });

    test('setThemeMode changes theme', () async {
      final provider = ThemeProvider();
      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, ThemeMode.dark);

      await provider.setThemeMode(ThemeMode.light);
      expect(provider.themeMode, ThemeMode.light);

      await provider.setThemeMode(ThemeMode.system);
      expect(provider.themeMode, ThemeMode.system);
    });

    test('toggleTheme switches between light and dark', () async {
      final provider = ThemeProvider();
      // toggleTheme toggles between light and dark (ignores system)
      // system != light, so first toggle goes to light
      await provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.light);

      await provider.toggleTheme();
      expect(provider.themeMode, ThemeMode.dark);
    });

    test('setThemeMode notifies listeners', () async {
      final provider = ThemeProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.setThemeMode(ThemeMode.dark);
      expect(notifyCount, greaterThan(0));
    });

    test('toggleTheme notifies listeners', () async {
      final provider = ThemeProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.toggleTheme();
      expect(notifyCount, greaterThan(0));
    });

    test('theme persists in storage', () async {
      final provider = ThemeProvider();
      await provider.setThemeMode(ThemeMode.dark);

      final stored = await SecureStorage.readThemeMode();
      expect(stored, 'dark');
    });
  });
}
