import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:tpe_mobile/models/auth_user.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/firebase_messaging_service.dart';
import 'package:tpe_mobile/services/secure_storage.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _api;

  AuthProvider({ApiService? api}) : _api = api ?? ApiService();
  AuthUser? _user;
  bool _isLoading = false;
  String? _error;
  bool _isInitialized = false;

  AuthUser? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get isInitialized => _isInitialized;
  bool get isStudent => _user?.isStudent ?? false;
  bool get isTeacher => _user?.isTeacher ?? false;
  bool get isDepartmentHead => _user?.isDepartmentHead ?? false;
  bool get isDean => _user?.isDean ?? false;
  bool get isAdministrator => _user?.isAdministrator ?? false;
  bool get isLocalDemo => _user?.isLocalDemo ?? false;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    await loadSession();
  }

  Future<void> loadSession() async {
    if (await SecureStorage.readLocalDemoMode()) {
      _user = _createLocalDemoUser();
      notifyListeners();
      return;
    }
    final userJson = await SecureStorage.readUser();
    final token = await SecureStorage.readToken();
    if (userJson != null && token != null) {
      try {
        _user = AuthUser.fromJson(
            jsonDecode(userJson) as Map<String, dynamic>, token);
      } catch (_) {
        _user = null;
      }
    }
    if (_user != null && !_user!.isLocalDemo) {
      unawaited(FirebaseMessagingService.registerCurrentDevice());
    }
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.login(email, password);
      final userData = data['data']['user'] as Map<String, dynamic>;
      final token = data['data']['token'] as String;
      _user = AuthUser.fromJson(userData, token);
      try {
        await SecureStorage.writeLocalDemoMode(false);
      } catch (error) {
        debugPrint('Unable to clear local demo mode: $error');
      }
      await SecureStorage.writeToken(token);
      await SecureStorage.writeUser(jsonEncode(userData));
      await SecureStorage.writeClientUuid(_user!.clientUuid ?? '');
      unawaited(FirebaseMessagingService.registerCurrentDevice());
      if (_user!.isActive) {
        try {
          await SecureStorage.saveOfflineCredentials(_user!.email, password);
        } catch (error) {
          debugPrint('Unable to save offline sign-in verifier: $error');
        }
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (e.isConnectionError) {
        try {
          final hasMatchingCredentials =
              await SecureStorage.verifyOfflineCredentials(email, password);
          final userJson = await SecureStorage.readUser();
          final token = await SecureStorage.readToken();
          if (hasMatchingCredentials && userJson != null && token != null) {
            final savedUser = AuthUser.fromJson(
                jsonDecode(userJson) as Map<String, dynamic>, token);
            if (savedUser.isActive &&
                savedUser.email.trim().toLowerCase() ==
                    email.trim().toLowerCase()) {
              _user = savedUser;
              _isLoading = false;
              _error = null;
              notifyListeners();
              return true;
            }
          }
        } catch (error) {
          debugPrint('Unable to restore offline sign-in: $error');
        }
      }
      _error = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> enterLocalDemo() async {
    try {
      await SecureStorage.writeLocalDemoMode(true);
    } catch (error) {
      debugPrint('Unable to persist local demo mode: $error');
    }
    _user = _createLocalDemoUser();
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  AuthUser _createLocalDemoUser() {
    return AuthUser(
      id: -1,
      name: 'Local Demo Student',
      email: 'demo@local.invalid',
      role: 'student',
      department: 'Sample Department',
      employeeOrStudentId: 'LOCAL-DEMO',
      isLocalDemo: true,
      token: '',
    );
  }

  Future<void> logout() async {
    final wasLocalDemo = isLocalDemo;
    _isLoading = true;
    notifyListeners();
    if (!wasLocalDemo) {
      await FirebaseMessagingService.unregisterCurrentDevice();
      try {
        await _api.logout();
      } catch (_) {}
    }
    _user = null;
    await SecureStorage.writeLocalDemoMode(false);
    if (!wasLocalDemo) {
      await SecureStorage.deleteUser();
      await SecureStorage.clearToken();
      await SecureStorage.clearOfflineCredentials();
      try {
        await _api.clearCachedResponses();
      } catch (_) {}
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _api.changePassword(
          currentPassword: currentPassword, newPassword: newPassword);
      if (_user != null) {
        try {
          await SecureStorage.clearOfflineCredentials();
          await SecureStorage.saveOfflineCredentials(_user!.email, newPassword);
        } catch (error) {
          debugPrint('Unable to update offline sign-in verifier: $error');
        }
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> requestPasswordReset(String email) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _api.requestPasswordReset(email);
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _api.resetPassword(
        email: email,
        token: token,
        newPassword: newPassword,
      );
      await SecureStorage.clearOfflineCredentials();
      _isLoading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
