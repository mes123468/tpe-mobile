import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/screens/admin_management_screen.dart';
import 'package:tpe_mobile/services/api_service.dart';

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

class _AdminApiService extends ApiService {
  int requestCount = 0;
  final userPages = <int>[];

  Map<String, dynamic> _emptyResponse() {
    requestCount++;
    return {
      'success': true,
      'data': [],
      'meta': {'current_page': 1, 'last_page': 2, 'total': 25},
    };
  }

  @override
  Future<Map<String, dynamic>> getAdminUsers(
      {String? search, String? role, int? departmentId, int? page}) async {
    userPages.add(page ?? 1);
    return _emptyResponse();
  }

  @override
  Future<Map<String, dynamic>> getAdminDepartments(
          {String? search, int? page}) async =>
      _emptyResponse();

  @override
  Future<Map<String, dynamic>> getAdminColleges() async {
    requestCount++;
    return {
      'success': true,
      'data': [
        {'id': 1, 'name': 'Technology College', 'code': 'TECH'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getAdminCourses(
          {String? search, int? departmentId, int? page}) async =>
      _emptyResponse();

  @override
  Future<Map<String, dynamic>> getAdminCriteriaCategories() async =>
      _emptyResponse();

  @override
  Future<Map<String, dynamic>> getAdminPeriods() async => _emptyResponse();

  @override
  Future<Map<String, dynamic>> getAdminAuditLogs(
          {String? action, String? tableName, int? page}) async =>
      _emptyResponse();

  @override
  Future<Map<String, dynamic>> getAdminEvaluationRatings({int? page}) async {
    requestCount++;
    return {
      'success': true,
      'data': [
        {
          'id': 42,
          'teacher': {'name': 'Teacher One'},
          'course': {'code': 'CS301', 'name': 'Database Systems'},
          'department': 'Computer Science',
          'academic_year': '2026/2027',
          'semester': 'First',
          'submitted_at': '2027-01-15',
          'comments': 'Helpful examples.',
          'ratings': [
            {
              'category': 'Teaching quality',
              'criterion': 'Explains concepts clearly',
              'score': 4,
              'max_score': 5,
              'comment': 'Clear explanations.',
            },
          ],
        },
      ],
      'meta': {'current_page': page ?? 1, 'last_page': 1, 'total': 1},
    };
  }
}

class _AdminAuthProvider extends AuthProvider {
  _AdminAuthProvider(this._administrator);

  final bool _administrator;

  @override
  bool get isAdministrator => _administrator;
}

void main() {
  Widget createScreen(
      {required AuthProvider authProvider, required ApiService api}) {
    return ChangeNotifierProvider<AuthProvider>.value(
      value: authProvider,
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('am')],
        localizationsDelegates: const [
          _MockAppLocalizationsDelegate(),
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: AdminManagementScreen(api: api),
      ),
    );
  }

  group('AdminManagementScreen', () {
    testWidgets('loads management areas for administrators',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createScreen(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      expect(find.text('admin_management'), findsOneWidget);
      expect(find.text('manage_users'), findsOneWidget);
      expect(find.byKey(const Key('create-admin-user')), findsOneWidget);
      expect(api.requestCount, 8);
      expect(api.userPages, [1]);

      await tester.tap(find.byKey(const Key('next-users-page')));
      await tester.pumpAndSettle();
      expect(api.userPages, [1, 2]);

      await tester.tap(find.text('criteria_setup'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create-criteria-category')), findsOneWidget);
    });

    testWidgets('administrators can expand submitted individual ratings',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createScreen(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      final ratingsTab = find.text('individual_ratings').first;
      await tester.ensureVisible(ratingsTab);
      await tester.tap(ratingsTab);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('admin-evaluation-rating-42')));
      await tester.pumpAndSettle();

      expect(find.text('Explains concepts clearly'), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
      expect(find.textContaining('Helpful examples.'), findsOneWidget);
    });

    testWidgets('does not request management data for non-admin users',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createScreen(authProvider: _AdminAuthProvider(false), api: api),
      );
      await tester.pumpAndSettle();

      expect(find.text('administrator_access_required'), findsOneWidget);
      expect(api.requestCount, 0);
    });

    testWidgets('uses college list when departments are empty',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createScreen(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('academic_setup'));
      await tester.pumpAndSettle();

      final createDepartment = find.byKey(const Key('create-admin-department'));
      expect(tester.widget<TextButton>(createDepartment).onPressed, isNotNull);
      await tester.tap(createDepartment);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>).first);
      await tester.pumpAndSettle();

      expect(find.text('Technology College'), findsOneWidget);
    });
  });
}
