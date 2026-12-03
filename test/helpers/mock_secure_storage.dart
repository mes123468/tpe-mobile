import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mock storage map shared across tests
final Map<String, String> mockStorage = {};

/// Sets up the FlutterSecureStorage method channel mock.
/// Call this in setUp() before any test that uses SecureStorage.
void setupMockSecureStorage() {
  mockStorage.clear();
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
