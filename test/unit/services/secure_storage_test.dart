import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/services/secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> mockStorage = {};

  void setupMockChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async {
      switch (call.method) {
        case 'write':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          mockStorage[args['key'] as String] = args['value'] as String;
          return null;
        case 'read':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          return mockStorage[args['key'] as String];
        case 'delete':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          mockStorage.remove(args['key'] as String);
          return null;
        case 'keychainAllKeys':
          return mockStorage.keys.toList();
        case 'deleteAll':
          mockStorage.clear();
          return null;
        default:
          return null;
      }
    });
  }

  setUp(() {
    mockStorage.clear();
    setupMockChannel();
  });

  group('SecureStorage', () {
    test('storage keys are defined', () {
      expect(SecureStorage, isNotNull);
    });

    test('writeToken and readToken are callable', () async {
      await SecureStorage.writeToken('test-token-123');
      final token = await SecureStorage.readToken();
      expect(token, 'test-token-123');
    });

    test('writeToken with null deletes token', () async {
      await SecureStorage.writeToken('temp-token');
      await SecureStorage.writeToken(null);
      final token = await SecureStorage.readToken();
      expect(token, isNull);
    });

    test('writeUser and readUser work', () async {
      await SecureStorage.writeUser('{"id":1,"name":"Test"}');
      final user = await SecureStorage.readUser();
      expect(user, '{"id":1,"name":"Test"}');
    });

    test('deleteUser removes user data', () async {
      await SecureStorage.writeUser('{"id":1}');
      await SecureStorage.deleteUser();
      final user = await SecureStorage.readUser();
      expect(user, isNull);
    });

    test('local demo mode can be persisted and cleared', () async {
      await SecureStorage.writeLocalDemoMode(true);
      expect(await SecureStorage.readLocalDemoMode(), isTrue);

      await SecureStorage.writeLocalDemoMode(false);
      expect(await SecureStorage.readLocalDemoMode(), isFalse);
    });

    test('writeLanguage and readLanguage work', () async {
      await SecureStorage.writeLanguage('am');
      final lang = await SecureStorage.readLanguage();
      expect(lang, 'am');
    });

    test('writeThemeMode and readThemeMode work', () async {
      await SecureStorage.writeThemeMode('dark');
      final mode = await SecureStorage.readThemeMode();
      expect(mode, 'dark');
    });

    test('writeClientUuid and readClientUuid work', () async {
      await SecureStorage.writeClientUuid('uuid-456');
      final uuid = await SecureStorage.readClientUuid();
      expect(uuid, 'uuid-456');
    });

    test('deleteToken removes token', () async {
      await SecureStorage.writeToken('to-delete');
      await SecureStorage.deleteToken();
      final token = await SecureStorage.readToken();
      expect(token, isNull);
    });

    test('clearAll removes all stored data', () async {
      await SecureStorage.writeToken('token');
      await SecureStorage.writeUser('user');
      await SecureStorage.writeLanguage('en');
      await SecureStorage.writeThemeMode('light');
      await SecureStorage.writeClientUuid('uuid');

      await SecureStorage.clearAll();

      expect(await SecureStorage.readToken(), isNull);
      expect(await SecureStorage.readUser(), isNull);
      expect(await SecureStorage.readLanguage(), isNull);
      expect(await SecureStorage.readThemeMode(), isNull);
      expect(await SecureStorage.readClientUuid(), isNull);
    });
  });
}
