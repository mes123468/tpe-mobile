import 'package:flutter_test/flutter_test.dart';
import '../../helpers/mock_secure_storage.dart';
import 'package:tpe_mobile/providers/language_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LanguageProvider', () {
    setUp(() {
      setupMockSecureStorage();
    });

    test('initial locale is English', () {
      final provider = LanguageProvider();
      expect(provider.languageCode, 'en');
      expect(provider.isAmharic, false);
    });

    test('setLanguage changes locale', () async {
      final provider = LanguageProvider();
      await provider.setLanguage('am');
      expect(provider.languageCode, 'am');
      expect(provider.isAmharic, true);
    });

    test('toggleLanguage switches between en and am', () async {
      final provider = LanguageProvider();
      expect(provider.languageCode, 'en');

      provider.toggleLanguage();
      expect(provider.languageCode, 'am');
      expect(provider.isAmharic, true);

      provider.toggleLanguage();
      expect(provider.languageCode, 'en');
      expect(provider.isAmharic, false);
    });

    test('setLanguage notifies listeners', () async {
      final provider = LanguageProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.setLanguage('am');
      expect(notifyCount, greaterThan(0));
    });

    test('toggleLanguage notifies listeners', () {
      final provider = LanguageProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      provider.toggleLanguage();
      expect(notifyCount, greaterThan(0));
    });

    test('locale getter returns current locale', () async {
      final provider = LanguageProvider();
      expect(provider.locale.languageCode, 'en');

      await provider.setLanguage('am');
      expect(provider.locale.languageCode, 'am');
    });
  });
}
