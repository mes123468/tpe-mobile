import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/notification.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/screens/notification_screen.dart';
import 'package:tpe_mobile/services/api_service.dart';
import '../helpers/mock_secure_storage.dart';

class _TestAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_TestAppLocalizationsDelegate old) => false;
}

class _FakeApiService extends ApiService {
  final List<AppNotification> notifications;
  int? markedReadId;
  int getNotificationsCallCount = 0;

  _FakeApiService(this.notifications) : super(dio: Dio());

  @override
  Future<List<AppNotification>> getNotifications(String locale) async {
    getNotificationsCallCount++;
    return notifications;
  }

  @override
  Future<void> markNotificationRead(int id) async {
    markedReadId = id;
  }
}

void main() {
  setUp(setupMockSecureStorage);

  Widget app(NotificationScreen screen, {AuthProvider? authProvider}) =>
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => authProvider ?? AuthProvider(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            _TestAppLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      );

  testWidgets('loads notifications from the API and marks them read',
      (tester) async {
    final api = _FakeApiService([
      AppNotification(
        id: 8,
        title: 'Result published',
        body: 'Your evaluation is ready.',
        type: 'result_published',
        isRead: false,
      ),
    ]);

    await tester.pumpWidget(app(NotificationScreen(api: api)));
    await tester.pumpAndSettle();

    expect(find.text('Result published'), findsOneWidget);
    expect(find.text('Your evaluation is ready.'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();

    expect(api.markedReadId, 8);
    expect(find.byIcon(Icons.mark_email_read), findsOneWidget);
  });

  testWidgets('local demo does not request notifications from the API',
      (tester) async {
    final api = _FakeApiService([]);
    final auth = AuthProvider();
    await auth.enterLocalDemo();

    await tester.pumpWidget(
      app(NotificationScreen(api: api), authProvider: auth),
    );
    await tester.pumpAndSettle();

    expect(api.getNotificationsCallCount, 0);
    expect(find.text('local_demo_no_notifications'), findsOneWidget);
  });
}
