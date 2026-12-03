import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import '../helpers/mock_secure_storage.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/screens/splash_screen.dart';
import 'package:tpe_mobile/widgets/app_logo.dart';

class _AdminSessionAuthProvider extends AuthProvider {
  @override
  bool get isAuthenticated => true;

  @override
  bool get isAdministrator => true;

  @override
  Future<void> initialize() async {}
}

void main() {
  group('SplashScreen', () {
    setUp(() {
      setupMockSecureStorage();
    });

    Widget createSplashScreen() {
      return MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: const SplashScreen(),
        ),
      );
    }

    // Note: SplashScreen contains a 2-second timer and navigation logic that is
    // difficult to test in isolation. The following tests verify the widget
    // renders correctly by checking immediately after pumpWidget, before the
    // timer fires. We skip pumpAndSettle to avoid timer/navigation issues.

    testWidgets('displays app logo', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.byType(AppLogo), findsOneWidget);
    });

    testWidgets('displays app title', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.text('Teacher Performance Evaluation'), findsOneWidget);
    });

    testWidgets('displays institution name', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.text('Wachemo University - Durame Campus'), findsOneWidget);
    });

    testWidgets('displays loading indicator', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('has correct background color', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, const Color(0xFF1E3A8A));
    });

    testWidgets('shows fade animation', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.byType(FadeTransition), findsWidgets);
    });

    testWidgets('content is centered', (WidgetTester tester) async {
      await tester.pumpWidget(createSplashScreen());
      expect(find.byType(Center), findsWidgets);
    });

    testWidgets('restores an administrator session to the admin dashboard',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        routes: {
          AppRoutes.adminDashboard: (_) =>
              const Scaffold(body: Text('Admin dashboard')),
        },
        home: ChangeNotifierProvider<AuthProvider>.value(
          value: _AdminSessionAuthProvider(),
          child: const SplashScreen(),
        ),
      ));

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('Admin dashboard'), findsOneWidget);
    });

    testWidgets('restores local demo mode to the student dashboard',
        (WidgetTester tester) async {
      mockStorage['tpe_local_demo_mode'] = 'true';
      await tester.pumpWidget(MaterialApp(
        routes: {
          AppRoutes.studentDashboard: (_) =>
              const Scaffold(body: Text('Student dashboard')),
        },
        home: ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(),
          child: const SplashScreen(),
        ),
      ));

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('Student dashboard'), findsOneWidget);
    });
  });
}
