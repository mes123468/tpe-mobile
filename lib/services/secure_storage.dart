import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static final _storage = const FlutterSecureStorage();

  static const String _tokenKey = 'tpe_auth_token';
  static const String _userKey = 'tpe_auth_user';
  static const String _languageKey = 'tpe_language';
  static const String _themeKey = 'tpe_theme_mode';
  static const String _clientUuidKey = 'tpe_client_uuid';
  static const String _offlineCredentialKey = 'tpe_offline_credential';
  static const String _localDemoModeKey = 'tpe_local_demo_mode';
  static const int _offlineCredentialIterations = 60000;

  static Future<void> writeToken(String? token) async {
    if (token == null) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  static Future<String?> readToken() => _storage.read(key: _tokenKey);

  static Future<void> writeUser(String userJson) async {
    await _storage.write(key: _userKey, value: userJson);
  }

  static Future<String?> readUser() => _storage.read(key: _userKey);

  static Future<void> writeLocalDemoMode(bool enabled) async {
    if (enabled) {
      await _storage.write(key: _localDemoModeKey, value: 'true');
    } else {
      await _storage.delete(key: _localDemoModeKey);
    }
  }

  static Future<bool> readLocalDemoMode() async =>
      await _storage.read(key: _localDemoModeKey) == 'true';

  static Future<void> deleteUser() async {
    await _storage.delete(key: _userKey);
  }

  static Future<void> writeLanguage(String languageCode) async {
    await _storage.write(key: _languageKey, value: languageCode);
  }

  static Future<String?> readLanguage() => _storage.read(key: _languageKey);

  static Future<void> writeThemeMode(String mode) async {
    await _storage.write(key: _themeKey, value: mode);
  }

  static Future<String?> readThemeMode() => _storage.read(key: _themeKey);

  static Future<void> writeClientUuid(String uuid) async {
    await _storage.write(key: _clientUuidKey, value: uuid);
  }

  static Future<String?> readClientUuid() => _storage.read(key: _clientUuidKey);

  static Future<void> deleteClientUuid() async {
    await _storage.delete(key: _clientUuidKey);
  }

  static Future<void> saveOfflineCredentials(
      String email, String password) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final verifier = _derivePasswordVerifier(password, salt);
    await _storage.write(
      key: _offlineCredentialKey,
      value: jsonEncode({
        'email': email.trim().toLowerCase(),
        'iterations': _offlineCredentialIterations,
        'salt': base64UrlEncode(salt),
        'verifier': base64UrlEncode(verifier),
      }),
    );
  }

  static Future<bool> verifyOfflineCredentials(
      String email, String password) async {
    final saved = await _storage.read(key: _offlineCredentialKey);
    if (saved == null) return false;

    try {
      final values = jsonDecode(saved) as Map<String, dynamic>;
      if (values['email'] != email.trim().toLowerCase() ||
          values['iterations'] != _offlineCredentialIterations) {
        return false;
      }
      final salt = base64Url.decode(values['salt'] as String);
      final expected = base64Url.decode(values['verifier'] as String);
      final actual = _derivePasswordVerifier(password, salt);
      if (actual.length != expected.length) return false;

      var difference = 0;
      for (var i = 0; i < actual.length; i++) {
        difference |= actual[i] ^ expected[i];
      }
      return difference == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearOfflineCredentials() async {
    await _storage.delete(key: _offlineCredentialKey);
  }

  static List<int> _derivePasswordVerifier(String password, List<int> salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final verifier = List<int>.from(block);
    for (var iteration = 1;
        iteration < _offlineCredentialIterations;
        iteration++) {
      block = hmac.convert(block).bytes;
      for (var i = 0; i < verifier.length; i++) {
        verifier[i] ^= block[i];
      }
    }
    return verifier;
  }

  static Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  static Future<void> clearToken() async {
    await _storage.delete(key: _tokenKey);
  }

  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
