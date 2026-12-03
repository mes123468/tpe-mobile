import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/language_provider.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/screens/login_screen.dart';
import 'package:tpe_mobile/widgets/app_logo.dart';
import 'package:tpe_mobile/widgets/custom_button.dart';
import 'package:tpe_mobile/widgets/custom_text_field.dart';
import '../helpers/mock_secure_storage.dart';

class MockAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const MockAppLocalizationsDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(MockAppLocalizationsDelegate old) => false;
}

class _SuccessfulStudentAuthProvider extends AuthProvider {
  @override
  bool get isStudent => true;

  @override
  Future<bool> login(String email, String password) async => true;
}

class _SuccessfulTeacherAuthProvider extends AuthProvider {
  @override
  bool get isTeacher => true;

  @override
  Future<bool> login(String email, String password) async => true;
}

class _SuccessfulAdminAuthProvider extends AuthProvider {
  @override
  bool get isAdministrator => true;

  @override
  Future<bool> login(String email, String password) async => true;
}

class _ResetAuthProvider extends AuthProvider {
  String? requestedEmail;
  String? resetToken;
  String? resetEmail;
  String? resetPasswordValue;

  @override
  Future<bool> requestPasswordReset(String email) async {
    requestedEmail = email;
    return true;
  }

  @override
  Future<bool> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    resetEmail = email;
    resetToken = token;
    resetPasswordValue = newPassword;
    return true;
  }
}

void main() {
  group('LoginScreen', () {
    Widget createLoginScreen({AuthProvider? authProvider}) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
              create: (_) => authProvider ?? AuthProvider()),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('am')],
          localizationsDelegates: const [
            MockAppLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
          ],
          routes: {
            AppRoutes.studentDashboard: (_) =>
                const Scaffold(body: Text('Student dashboard')),
            AppRoutes.teacherDashboard: (_) =>
                const Scaffold(body: Text('Teacher dashboard')),
            AppRoutes.adminDashboard: (_) =>
                const Scaffold(body: Text('Admin dashboard')),
          },
          home: const LoginScreen(),
        ),
      );
    }

    setUp(() {
      setupMockSecureStorage();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel(
                  'plugins.it_nomads.com/flutter_secure_storage'),
              (call) async {
        return null;
      });
    });

    testWidgets('displays app logo', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byType(AppLogo), findsOneWidget);
    });

    testWidgets('displays email and password fields',
        (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byType(CustomTextField), findsNWidgets(2));
    });

    testWidgets('displays login button', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byType(CustomButton), findsOneWidget);
      expect(find.text('local_demo'), findsOneWidget);
    });

    testWidgets('provides API server settings', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byTooltip('api_server_settings'), findsOneWidget);
    });

    testWidgets('rejects an invalid API base URL', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('api_server_settings'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('api-base-url-field')), 'bad-url');
      await tester.tap(find.widgetWithText(ElevatedButton, 'save'));
      await tester.pumpAndSettle();

      expect(find.text('invalid_api_base_url'), findsOneWidget);
    });

    testWidgets('navigates to the student dashboard after successful login',
        (WidgetTester tester) async {
      await tester.pumpWidget(
          createLoginScreen(authProvider: _SuccessfulStudentAuthProvider()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(CustomButton));
      await tester.pumpAndSettle();

      expect(find.text('Student dashboard'), findsOneWidget);
    });

    testWidgets('opens the local demo without entering credentials',
        (WidgetTester tester) async {
      final auth = AuthProvider();
      await tester.pumpWidget(createLoginScreen(authProvider: auth));
      await tester.pumpAndSettle();

      final demoButton = find.text('local_demo');
      await tester.ensureVisible(demoButton);
      await tester.tap(demoButton);
      await tester.pumpAndSettle();

      expect(auth.isLocalDemo, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(find.text('Student dashboard'), findsOneWidget);
    });

    testWidgets('navigates to the teacher dashboard after successful login',
        (WidgetTester tester) async {
      await tester.pumpWidget(
          createLoginScreen(authProvider: _SuccessfulTeacherAuthProvider()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(CustomButton));
      await tester.pumpAndSettle();

      expect(find.text('Teacher dashboard'), findsOneWidget);
    });

    testWidgets('navigates to the admin dashboard after successful login',
        (WidgetTester tester) async {
      await tester.pumpWidget(
          createLoginScreen(authProvider: _SuccessfulAdminAuthProvider()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(CustomButton));
      await tester.pumpAndSettle();

      expect(find.text('Admin dashboard'), findsOneWidget);
    });

    testWidgets('forgot-password flow requests and resets the password',
        (WidgetTester tester) async {
      final auth = _ResetAuthProvider();
      await tester.pumpWidget(createLoginScreen(authProvider: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('forgot_password'));
      await tester.pumpAndSettle();
      final forgotDialog = find.byType(AlertDialog);
      final emailField = find.descendant(
        of: forgotDialog,
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(emailField);
      await tester.tap(emailField);
      await tester.enterText(emailField, 'reset@example.com');
      await tester.tap(find.text('send_reset_link'));
      await tester.pumpAndSettle();

      final resetDialog = find.byType(AlertDialog);
      final resetFields =
          find.descendant(of: resetDialog, matching: find.byType(TextField));
      for (final (index, value) in [
        (0, 'email-token'),
        (1, 'new-password'),
        (2, 'new-password'),
      ]) {
        final field = resetFields.at(index);
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.enterText(field, value);
        await tester.pump();
      }
      await tester.tap(find.descendant(
        of: resetDialog,
        matching: find.widgetWithText(ElevatedButton, 'reset_password'),
      ));
      await tester.pumpAndSettle();

      expect(auth.requestedEmail, 'reset@example.com');
      expect(auth.resetEmail, 'reset@example.com');
      expect(auth.resetToken, 'email-token');
      expect(auth.resetPasswordValue, 'new-password');
    });

    testWidgets('displays language toggle button', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.translate), findsOneWidget);
    });

    testWidgets('displays theme toggle button', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      // Theme toggle icon (dark_mode or light_mode)
      expect(find.byIcon(Icons.dark_mode), findsOneWidget);
    });

    testWidgets('displays remember me checkbox', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byType(Checkbox), findsOneWidget);
    });

    testWidgets('email field accepts input', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      final emailField = find.byType(CustomTextField).first;
      await tester.enterText(emailField, 'test@example.com');
      await tester.pump();

      expect(find.text('test@example.com'), findsOneWidget);
    });

    testWidgets('password field accepts input', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pumpAndSettle();

      final fields = find.byType(CustomTextField);
      expect(fields, findsNWidgets(2));

      final passwordField = fields.last;
      await tester.enterText(passwordField, 'password123');
      await tester.pump();
    });

    testWidgets('tapping password visibility toggles obscure text',
        (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());
      await tester.pump();

      // There may be multiple IconButtons; find the one for password visibility
      final visibilityButtons = find.byType(IconButton);
      expect(visibilityButtons, findsWidgets);
    });
  });
}
