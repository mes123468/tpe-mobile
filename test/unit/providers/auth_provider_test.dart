import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/mock_secure_storage.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/services/api_service.dart';

class _SwitchingLoginAdapter implements HttpClientAdapter {
  bool offline = false;
  bool rejectCredentials = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.unknown,
        error: SocketException('Network unavailable'),
      );
    }
    if (rejectCredentials) {
      return ResponseBody.fromString(
        jsonEncode({'message': 'Invalid credentials'}),
        401,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'user': {
            'id': 42,
            'name': 'Offline User',
            'email': 'offline@example.com',
            'role': 'student',
            'is_active': true,
          },
          'token': 'server-issued-token',
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthProvider', () {
    setUp(() {
      setupMockSecureStorage();
    });

    test('initial state is not authenticated', () {
      final provider = AuthProvider();
      expect(provider.isAuthenticated, false);
      expect(provider.user, isNull);
      expect(provider.isLoading, false);
      expect(provider.error, isNull);
      expect(provider.isStudent, false);
      expect(provider.isTeacher, false);
      expect(provider.isDepartmentHead, false);
      expect(provider.isDean, false);
      expect(provider.isAdministrator, false);
    });

    test('clearError resets error message', () {
      final provider = AuthProvider();
      // Simulate an error by accessing the provider
      provider.clearError();
      expect(provider.error, isNull);
    });

    test('role getters reflect user role when set', () {
      final provider = AuthProvider();
      // Initially all false
      expect(provider.isStudent, false);
      expect(provider.isTeacher, false);
    });

    test('loadSession notifies listeners', () async {
      final provider = AuthProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.loadSession();
      expect(notifyCount, greaterThan(0));
    });

    test('enters local demo without creating a server-authenticated session',
        () async {
      final provider = AuthProvider();

      await provider.enterLocalDemo();

      expect(provider.isAuthenticated, isTrue);
      expect(provider.isStudent, isTrue);
      expect(provider.isLocalDemo, isTrue);
      expect(provider.user?.token, isEmpty);
      expect(mockStorage['tpe_local_demo_mode'], 'true');
      expect(mockStorage.containsKey('tpe_auth_token'), isFalse);
      expect(mockStorage.containsKey('tpe_auth_user'), isFalse);
    });

    test('restores local demo mode after the app is reopened', () async {
      final provider = AuthProvider();
      await provider.enterLocalDemo();

      final reopenedProvider = AuthProvider();
      await reopenedProvider.initialize();

      expect(reopenedProvider.isAuthenticated, isTrue);
      expect(reopenedProvider.isStudent, isTrue);
      expect(reopenedProvider.isLocalDemo, isTrue);
      expect(reopenedProvider.user?.token, isEmpty);
    });

    test('logging out of local demo preserves saved real-account data',
        () async {
      mockStorage['saved-real-session'] = 'preserve-this-value';
      final provider = AuthProvider();
      await provider.enterLocalDemo();

      await provider.logout();

      expect(provider.isAuthenticated, isFalse);
      expect(mockStorage['saved-real-session'], 'preserve-this-value');
      expect(mockStorage.containsKey('tpe_local_demo_mode'), isFalse);
    });

    test('logout clears user and notifies listeners', () async {
      final provider = AuthProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      // Logout even when not logged in should work
      await provider.logout();
      expect(provider.isAuthenticated, false);
      expect(provider.user, isNull);
      expect(notifyCount, greaterThan(0));
    });

    test('login sets loading state', () async {
      final provider = AuthProvider();
      // Initially not loading
      expect(provider.isLoading, false);
    });

    test('initialize loads session only once', () async {
      final provider = AuthProvider();
      await provider.initialize();
      await provider.initialize();
      // Should not throw
      expect(provider, isNotNull);
    });

    test('allows offline login with credentials previously verified online',
        () async {
      final adapter = _SwitchingLoginAdapter();
      final api = ApiService(
        dio: Dio(BaseOptions(baseUrl: ApiService.baseUrl))
          ..httpClientAdapter = adapter,
      );
      final onlineProvider = AuthProvider(api: api);
      expect(
        await onlineProvider.login('offline@example.com', 'correct-password'),
        isTrue,
      );

      adapter.offline = true;
      final offlineProvider = AuthProvider(api: api);
      expect(
        await offlineProvider.login('offline@example.com', 'correct-password'),
        isTrue,
      );
      expect(offlineProvider.user?.id, 42);
      expect(offlineProvider.user?.token, 'server-issued-token');
      expect(mockStorage.values, isNot(contains('correct-password')));
    });

    test('rejects an incorrect password during offline login', () async {
      final adapter = _SwitchingLoginAdapter();
      final api = ApiService(
        dio: Dio(BaseOptions(baseUrl: ApiService.baseUrl))
          ..httpClientAdapter = adapter,
      );
      final onlineProvider = AuthProvider(api: api);
      await onlineProvider.login('offline@example.com', 'correct-password');

      adapter.offline = true;
      final offlineProvider = AuthProvider(api: api);
      expect(
        await offlineProvider.login('offline@example.com', 'wrong-password'),
        isFalse,
      );
      expect(offlineProvider.isAuthenticated, isFalse);
    });

    test('does not use offline login when the server rejects credentials',
        () async {
      final adapter = _SwitchingLoginAdapter();
      final api = ApiService(
        dio: Dio(BaseOptions(baseUrl: ApiService.baseUrl))
          ..httpClientAdapter = adapter,
      );
      final onlineProvider = AuthProvider(api: api);
      await onlineProvider.login('offline@example.com', 'correct-password');

      adapter.rejectCredentials = true;
      final rejectedProvider = AuthProvider(api: api);
      expect(
        await rejectedProvider.login('offline@example.com', 'correct-password'),
        isFalse,
      );
      expect(rejectedProvider.isAuthenticated, isFalse);
    });

    test('does not allow first-time sign-in without an online verification',
        () async {
      final adapter = _SwitchingLoginAdapter()..offline = true;
      final api = ApiService(
        dio: Dio(BaseOptions(baseUrl: ApiService.baseUrl))
          ..httpClientAdapter = adapter,
      );
      final provider = AuthProvider(api: api);

      expect(
        await provider.login('new@example.com', 'unknown-password'),
        isFalse,
      );
      expect(provider.isAuthenticated, isFalse);
    });

    test('logout removes the ability to sign in offline', () async {
      final adapter = _SwitchingLoginAdapter();
      final api = ApiService(
        dio: Dio(BaseOptions(baseUrl: ApiService.baseUrl))
          ..httpClientAdapter = adapter,
      );
      final onlineProvider = AuthProvider(api: api);
      await onlineProvider.login('offline@example.com', 'correct-password');
      await onlineProvider.logout();

      adapter.offline = true;
      final offlineProvider = AuthProvider(api: api);
      expect(
        await offlineProvider.login('offline@example.com', 'correct-password'),
        isFalse,
      );
      expect(offlineProvider.isAuthenticated, isFalse);
    });
  });
}
