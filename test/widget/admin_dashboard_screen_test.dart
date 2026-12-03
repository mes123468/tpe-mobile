import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/screens/admin_dashboard_screen.dart';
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

class _AdminAuthProvider extends AuthProvider {
  _AdminAuthProvider(this._isAdministrator);

  final bool _isAdministrator;

  @override
  bool get isAdministrator => _isAdministrator;
}

class _AdminApiService extends ApiService {
  _AdminApiService() : super(dio: Dio());

  int requestCount = 0;
  int closeCount = 0;
  int publishCount = 0;
  Map<String, dynamic>? createdPeriod;
  final List<Map<String, dynamic>> periods = [
    {
      'id': 8,
      'academic_year': '2026/2027',
      'semester': 'Second',
      'start_date': '2026-11-01',
      'end_date': '2026-12-01',
      'min_response_threshold': 5,
      'status': 'open',
      'can_close': true,
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getSharedFiles({
    bool sent = false,
  }) async =>
      [];

  Map<String, dynamic> _collection(
          int total, List<Map<String, dynamic>> rows) =>
      {
        'success': true,
        'data': rows,
        'meta': {'total': total},
      };

  @override
  Future<Map<String, dynamic>> getAdminUsers(
      {String? search, String? role, int? departmentId, int? page}) async {
    requestCount++;
    return _collection(5, []);
  }

  @override
  Future<Map<String, dynamic>> getAdminDepartments(
      {String? search, int? page}) async {
    requestCount++;
    return _collection(3, []);
  }

  @override
  Future<Map<String, dynamic>> getAdminCourses(
      {String? search, int? departmentId, int? page}) async {
    requestCount++;
    return _collection(7, []);
  }

  @override
  Future<Map<String, dynamic>> getAdminPeriods() async {
    requestCount++;
    return _collection(2, periods);
  }

  @override
  Future<Map<String, dynamic>> createAdminPeriod({
    required String academicYear,
    required String semester,
    required String startDate,
    required String endDate,
    required int minResponseThreshold,
  }) async {
    createdPeriod = {
      'academic_year': academicYear,
      'semester': semester,
      'start_date': startDate,
      'end_date': endDate,
      'min_response_threshold': minResponseThreshold,
    };
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> openAdminPeriod(int periodId) async =>
      {'success': true};

  @override
  Future<Map<String, dynamic>> closeAdminPeriod(int periodId) async {
    closeCount++;
    periods.single['status'] = 'closed';
    periods.single['can_close'] = false;
    periods.single['can_publish'] = true;
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> publishAdminPeriod(int periodId) async {
    publishCount++;
    periods.single['status'] = 'published';
    periods.single['can_publish'] = false;
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> getAdminParticipation() async {
    requestCount++;
    return {
      'success': true,
      'data': {
        'period': {'academic_year': '2026/2027', 'semester': 'Second'},
        'summary': {
          'total_expected': 40,
          'completed': 33,
          'pending': 7,
          'participation_rate': 82.5,
        },
      },
    };
  }

  @override
  Future<Map<String, dynamic>> getAdminAuditLogs(
      {String? action, String? tableName, int? page}) async {
    requestCount++;
    return {
      'success': true,
      'data': [
        {
          'action': 'OPEN_PERIOD',
          'user': 'System Administrator',
          'created_at': '2026-11-25T09:00:00Z',
        },
      ],
    };
  }
}

void main() {
  group('AdminDashboardScreen', () {
    Widget createDashboard({
      required AuthProvider authProvider,
      required ApiService api,
    }) {
      return ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider,
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('am')],
          localizationsDelegates: const [
            _MockAppLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: AdminDashboardScreen(api: api),
        ),
      );
    }

    testWidgets('loads administrator metrics and evaluation activity',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createDashboard(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      expect(find.text('admin_dashboard'), findsOneWidget);
      expect(find.text('users'), findsOneWidget);
      expect(find.text('departments'), findsOneWidget);
      expect(find.text('courses'), findsOneWidget);
      expect(find.text('evaluation_periods'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.byKey(const Key('open-admin-management')), findsOneWidget);
      expect(find.text('2026/2027 · Second'), findsNWidgets(2));
      await tester.dragUntilVisible(
        find.text('82.5%'),
        find.byType(ListView),
        const Offset(0, -350),
      );
      expect(find.text('82.5%'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('OPEN_PERIOD'),
        find.byType(ListView),
        const Offset(0, -400),
      );
      expect(find.text('OPEN_PERIOD'), findsOneWidget);
      expect(api.requestCount, 8);
    });

    testWidgets('does not request admin data for a non-admin user',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createDashboard(authProvider: _AdminAuthProvider(false), api: api),
      );
      await tester.pumpAndSettle();

      expect(find.text('administrator_access_required'), findsOneWidget);
      expect(api.requestCount, 0);
    });

    testWidgets('shows evaluation period management controls',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createDashboard(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      expect(find.text('manage_evaluation_periods'), findsOneWidget);
      expect(find.byKey(const Key('create-period')), findsOneWidget);
    });

    testWidgets('confirms closing a period before updating its status',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createDashboard(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      final closeButton = find.byKey(const Key('close-period-8'));
      await tester.ensureVisible(closeButton);
      await tester.tap(closeButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('confirm-period-action')), findsOneWidget);
      expect(api.closeCount, 0);
      await tester.tap(find.byKey(const Key('confirm-period-action')));
      await tester.pumpAndSettle();

      expect(api.closeCount, 1);
      expect(find.byKey(const Key('publish-period-8')), findsOneWidget);
      expect(find.text('period_status_closed'), findsOneWidget);
    });

    testWidgets('validates required fields before creating a period',
        (WidgetTester tester) async {
      final api = _AdminApiService();
      await tester.pumpWidget(
        createDashboard(authProvider: _AdminAuthProvider(true), api: api),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('create-period')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('submit-create-period')));
      await tester.pumpAndSettle();

      expect(find.text('field_required'), findsNWidgets(4));
      expect(api.createdPeriod, isNull);
    });
  });
}
