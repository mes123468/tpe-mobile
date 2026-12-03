import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tpe_mobile/routes/app_routes.dart';

class FirebaseMessagingService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static bool _isInitialized = false;

  static Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      FirebaseMessaging.onMessageOpenedApp.listen(_openNotifications);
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
