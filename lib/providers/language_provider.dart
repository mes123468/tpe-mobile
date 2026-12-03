import 'package:flutter/widgets.dart';
import 'package:tpe_mobile/services/secure_storage.dart';

class LanguageProvider extends ChangeNotifier {
  Locale _locale = const Locale('en');

  Locale get locale => _locale;
  String get languageCode => _locale.languageCode;
  bool get isAmharic => _locale.languageCode == 'am';

  LanguageProvider() {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await SecureStorage.readLanguage();
    if (saved != null) {
      _locale = Locale(saved);
    }
    notifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    _locale = Locale(languageCode);
    await SecureStorage.writeLanguage(languageCode);
    notifyListeners();
  }

  void toggleLanguage() {
    _locale =
        _locale.languageCode == 'en' ? const Locale('am') : const Locale('en');
    SecureStorage.writeLanguage(_locale.languageCode);
    notifyListeners();
  }
}
