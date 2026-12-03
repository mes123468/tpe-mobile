import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/services/api_service.dart';

class FirebaseMessagingService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static bool _isInitialized = false;
  static bool _isAuthenticated = false;

  static Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      FirebaseMessaging.onMessageOpenedApp.listen(_openNotifications);
      // The backend currently targets FCM registration tokens, not installation IDs.
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((token) {
        if (_isAuthenticated) unawaited(_registerToken(token));
      });
      final initialMessage = await messaging.getInitialMessage();
      _isInitialized = true;
      if (initialMessage != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openNotifications(initialMessage);
        });
      }
    } catch (_) {
      debugPrint(
          'Firebase Messaging is unavailable; configure Firebase to enable push notifications.');
    }
  }

  static Future<void> registerCurrentDevice() async {
    await initialize();
    if (!_isInitialized) return;

    _isAuthenticated = true;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _registerToken(token);
    } catch (error) {
      debugPrint('Unable to register Firebase device token: $error');
    }
  }

  static Future<void> unregisterCurrentDevice() async {
    if (!_isAuthenticated || !_isInitialized) return;

    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await ApiService().unregisterFcmToken(token);
    } catch (error) {
      debugPrint('Unable to remove Firebase device token: $error');
    } finally {
      _isAuthenticated = false;
    }
  }

  static Future<void> _registerToken(String token) async {
    final platform =
        defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    try {
      await ApiService().registerFcmToken(token, platform);
    } catch (error) {
      debugPrint('Unable to register Firebase device token: $error');
    }
  }

  static void handleNotification(Map<String, dynamic>? data) {
    final title = data?['title']?.toString();
    if (title == null || title.isEmpty) return;
    final context = navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(title)),
    );
  }

  static void _showForegroundNotification(RemoteMessage message) {
    final data = Map<String, dynamic>.from(message.data);
    final title = message.notification?.title;
    if (title != null) data['title'] = title;
    handleNotification(data);
  }

  static void _openNotifications(RemoteMessage message) {
    handleNotification({
      ...message.data,
      if (message.notification?.title != null)
        'title': message.notification!.title,
    });
    navigatorKey.currentState?.pushNamed(AppRoutes.notifications);
  }
}
