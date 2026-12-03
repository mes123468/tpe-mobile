import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/auth_user.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/screens/student_dashboard_screen.dart';

class _MockAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _MockAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_MockAppLocalizationsDelegate old) => false;
}

class _StudentAuthProvider extends AuthProvider {
  _StudentAuthProvider({required this.localDemo});

  final bool localDemo;

  @override
  AuthUser? get user => AuthUser(
        id: 1,
        name: 'Test Student',
        email: 'student@example.test',
        role: 'student',
        department: 'Computer Science',
        employeeOrStudentId: 'STU-001',
        isLocalDemo: localDemo,
        token: 'test-token',
      );

  @override
  bool get isStudent => true;

  @override
  bool get isLocalDemo => localDemo;
}

class _StudentEvaluationProvider extends EvaluationProvider {
  @override
  Future<void> loadLocalDemoData(String locale, {String? semester}) async {}

  @override
  Future<void> loadOfflineCount() async {}
}

void main() {
  group('StudentDashboardScreen', () {
    Widget createDashboard({required bool localDemo}) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(
            value: _StudentAuthProvider(localDemo: localDemo),
          ),
          ChangeNotifierProvider<EvaluationProvider>(
            create: (_) => _StudentEvaluationProvider(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('am')],
          localizationsDelegates: const [
            _MockAppLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const StudentDashboardScreen(),
        ),
      );
    }

    testWidgets('renders student details and dashboard sections',
        (WidgetTester tester) async {
      await tester.pumpWidget(createDashboard(localDemo: true));
      await tester.pumpAndSettle();

      expect(find.text('dashboard'), findsOneWidget);
      expect(find.text('welcome, Test Student'), findsOneWidget);
      expect(find.text('STU-001'), findsOneWidget);
      expect(find.text('Computer Science'), findsOneWidget);
      expect(find.text('local_demo_banner'), findsOneWidget);
      expect(find.text('start_evaluation'), findsNWidgets(2));
    });
  });
}
