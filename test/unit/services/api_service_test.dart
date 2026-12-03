import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../helpers/mock_secure_storage.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/database_helper.dart';

class _MemoryApiResponseCache implements ApiResponseCache {
  final Map<String, String> responses = {};

  @override
  Future<String?> getApiResponse(String key) async => responses[key];

  @override
  Future<void> saveApiResponse(String key, String response) async {
    responses[key] = response;
  }

  @override
  Future<void> clearApiResponseCache() async => responses.clear();
}

class _ConfigDatabaseHelper extends DatabaseHelper {
  _ConfigDatabaseHelper(this.pendingCount);

  final int pendingCount;
  int cacheClearCount = 0;

  @override
  Future<int> countPending() async => pendingCount;

  @override
  Future<void> clearApiResponseCache() async {
    cacheClearCount++;
  }
}

class _SwitchingHttpClientAdapter implements HttpClientAdapter {
  bool offline = false;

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
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'id': 4,
          'academic_year': '2025/2026',
          'semester': '1',
          'start_date': '2025-01-01',
          'end_date': '2025-06-30',
          'status': 'open',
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

Dio _dioReturning(dynamic data,
    {void Function(RequestOptions options)? onRequest}) {
  final dio = Dio(BaseOptions(baseUrl: ApiService.baseUrl));
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) {
      onRequest?.call(options);
      handler.resolve(Response(requestOptions: options, data: data));
    },
  ));
  return dio;
}

Map<String, dynamic> _submission({required int id, required String status}) => {
      'id': id,
      'teacher_id': 7,
      'course_id': 11,
      'evaluation_period_id': 4,
      'status': status,
      'teacher': {'id': 7, 'name': 'Teacher'},
      'course': {'id': 11, 'code': 'CS101', 'name': 'Computer Science'},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiException', () {
    test('creates with statusCode and message', () {
      final exception = ApiException(statusCode: 401, message: 'Unauthorized');

      expect(exception.statusCode, 401);
      expect(exception.message, 'Unauthorized');
      expect(exception.toString(), contains('401'));
      expect(exception.toString(), contains('Unauthorized'));
    });

    test('creates with null statusCode', () {
      final exception = ApiException(message: 'Network error');

      expect(exception.statusCode, isNull);
      expect(exception.message, 'Network error');
    });

    test('toString includes both fields', () {
      final exception = ApiException(statusCode: 500, message: 'Server error');
      final string = exception.toString();

      expect(string, contains('ApiException'));
      expect(string, contains('500'));
      expect(string, contains('Server error'));
    });
  });

  group('ApiService', () {
    test('baseUrl is defined', () {
      expect(
        ApiService.baseUrl,
        anyOf(
          'http://127.0.0.1:3000/api/v1',
          'http://10.0.2.2:3000/api/v1',
        ),
      );
    });

    test('explains how to fix an unreachable API server', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://192.168.1.25:8000/api/v1'));
      dio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) => handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      ));
      final service = ApiService(dio: dio);

      await expectLater(
        service.login('user@example.com', 'password'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            allOf(contains('192.168.1.25:8000'), contains('Server settings')),
          ),
        ),
      );
    });

    test('serves the last successful GET response when the API is offline',
        () async {
      setupMockSecureStorage();
      final dio = Dio(BaseOptions(baseUrl: ApiService.baseUrl));
      final adapter = _SwitchingHttpClientAdapter();
      dio.httpClientAdapter = adapter;
      final cache = _MemoryApiResponseCache();
      final service = ApiService(dio: dio, cache: cache);

      final onlinePeriod = await service.getActivePeriod();
      expect(cache.responses, isNotEmpty);
      adapter.offline = true;
      final offlinePeriod = await service.getActivePeriod();

      expect(onlinePeriod?.id, 4);
      expect(offlinePeriod?.id, 4);
      expect(offlinePeriod?.semester, '1');
    });

    test('validates and persists the configured API base URL', () async {
      SharedPreferences.setMockInitialValues({});
      setupMockSecureStorage();
      final database = _ConfigDatabaseHelper(0);

      expect(
        ApiService.normalizeBaseUrl(' http://192.168.1.25:8000/api/v1/ '),
        'http://192.168.1.25:8000/api/v1',
      );
      expect(
        ApiService.normalizeBaseUrl('https://api.example.test/'),
        'https://api.example.test/api/v1',
      );
      expect(
        ApiService.normalizeBaseUrl(
          'https://api.example.test/api/v1/api/v1/',
        ),
        'https://api.example.test/api/v1',
      );
      expect(ApiService.normalizeBaseUrl('192.168.1.25:8000'), isNull);
      expect(ApiService.normalizeBaseUrl('ftp://example.com/api/v1'), isNull);
      expect(ApiService.normalizeBaseUrl('https://example.com/api'), isNull);

      await ApiService.saveBaseUrl(
        'http://192.168.1.25:8000/api/v1',
        database: database,
      );
      expect(ApiService.baseUrl, 'http://192.168.1.25:8000/api/v1');
      await ApiService.loadConfiguredBaseUrl();
      expect(ApiService.baseUrl, 'http://192.168.1.25:8000/api/v1');

      await ApiService.clearSavedBaseUrl(database: database);
      expect(
        ApiService.baseUrl,
        anyOf(
          'http://127.0.0.1:3000/api/v1',
          'http://10.0.2.2:3000/api/v1',
        ),
      );
    });

    test('requires HTTPS when validating a production API URL', () {
      expect(
        ApiService.normalizeBaseUrl(
          'http://api.example.test/api/v1',
          requireHttps: true,
        ),
        isNull,
      );
      expect(
        ApiService.normalizeBaseUrl(
          'https://api.example.test/api/v1',
          requireHttps: true,
        ),
        'https://api.example.test/api/v1',
      );
    });

    test('blocks API server changes while evaluations are pending', () async {
      SharedPreferences.setMockInitialValues({
        'tpe_api_base_url': 'https://old.example.test/api/v1',
      });
      await ApiService.loadConfiguredBaseUrl();
      final database = _ConfigDatabaseHelper(1);

      await expectLater(
        ApiService.saveBaseUrl(
          'https://new.example.test/api/v1',
          database: database,
        ),
        throwsA(isA<PendingApiServerChangeException>()),
      );

      expect(ApiService.baseUrl, 'https://old.example.test/api/v1');
      expect(database.cacheClearCount, 0);
      await ApiService.clearSavedBaseUrl(database: _ConfigDatabaseHelper(0));
    });

    test('clears prior server credentials and cache when changing servers',
        () async {
      SharedPreferences.setMockInitialValues({
        'tpe_api_base_url': 'https://old.example.test/api/v1',
      });
      await ApiService.loadConfiguredBaseUrl();
      setupMockSecureStorage();
      mockStorage['tpe_auth_token'] = 'old-server-token';
      mockStorage['tpe_auth_user'] = '{"id":1}';
      mockStorage['tpe_offline_credential'] = 'old-verifier';
      mockStorage['tpe_client_uuid'] = 'old-client';
      final database = _ConfigDatabaseHelper(0);

      await ApiService.saveBaseUrl(
        'https://new.example.test/api/v1',
        database: database,
      );

      expect(mockStorage, isEmpty);
      expect(database.cacheClearCount, 1);
      expect(ApiService.baseUrl, 'https://new.example.test/api/v1');
      await ApiService.clearSavedBaseUrl(database: database);
    });

    test('applies a saved URL to API clients already created', () async {
      SharedPreferences.setMockInitialValues({});
      setupMockSecureStorage();
      final dio = Dio(BaseOptions(baseUrl: ApiService.baseUrl));
      final service = ApiService(dio: dio);
      Uri? requestUri;
      dio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) {
          requestUri = options.uri;
          handler.resolve(
            Response(
                requestOptions: options, data: {'data': <String, dynamic>{}}),
          );
        },
      ));
      await ApiService.saveBaseUrl(
        'http://192.168.1.25:8000/api/v1',
        database: _ConfigDatabaseHelper(0),
      );

      await service.login('user@example.com', 'password');

      expect(
        requestUri,
        Uri.parse('http://192.168.1.25:8000/api/v1/auth/login'),
      );
      await ApiService.clearSavedBaseUrl(database: _ConfigDatabaseHelper(0));
    });

    test('can be instantiated', () {
      final service = ApiService();
      expect(service, isNotNull);
    });

    test('parses pending evaluations from Dio decoded JSON', () async {
      final service = ApiService(
        dio: _dioReturning({
          'success': true,
          'data': {
            'current_page': 1,
            'data': [_submission(id: 1, status: 'submitted')],
          },
        }),
      );

      final submissions = await service.getPendingEvaluations();

      expect(submissions, hasLength(1));
      expect(submissions.single.status, 'submitted');
      expect(submissions.single.teacherName, 'Teacher');
      expect(submissions.single.teacherId, 7);
      expect(submissions.single.courseId, 11);
      expect(submissions.single.evaluationPeriodId, 4);
    });

    test('loads submitted evaluations from the submitted endpoint', () async {
      String? requestedPath;
      final service = ApiService(
        dio: _dioReturning(
          {
            'success': true,
            'data': [_submission(id: 2, status: 'submitted')],
          },
          onRequest: (options) => requestedPath = options.path,
        ),
      );

      final submissions = await service.getSubmittedEvaluations();

      expect(requestedPath, '/evaluations/submitted');
      expect(submissions, hasLength(1));
      expect(submissions.single.isCompleted, isTrue);
    });

    test('returns null when the API has no active evaluation period', () async {
      final service = ApiService(
        dio: _dioReturning(
            {'success': true, 'message': 'No active period.', 'data': null}),
      );

      expect(await service.getActivePeriod(), isNull);
    });

    test('requests evaluation form for the selected semester', () async {
      String? requestedSemester;
      final service = ApiService(
        dio: _dioReturning(
          {'success': true, 'data': {}},
          onRequest: (options) {
            requestedSemester = options.queryParameters['semester'] as String?;
          },
        ),
      );

      await service.getEvaluationForm(semester: 'First');

      expect(requestedSemester, 'First');
    });

    test('requests administrator dashboard resources', () async {
      final requestedPaths = <String>[];
      final service = ApiService(
        dio: _dioReturning(
          {
            'success': true,
            'data': [],
            'meta': {'total': 0}
          },
          onRequest: (options) => requestedPaths.add(options.path),
        ),
      );

      await service.getAdminUsers();
      await service.getAdminColleges();
      await service.getAdminDepartments();
      await service.getAdminCourses();
      await service.getAdminPeriods();
      await service.getAdminParticipation();
      await service.getAdminAuditLogs();

      expect(
        requestedPaths,
        [
          '/admin/users',
          '/admin/colleges',
          '/admin/departments',
          '/admin/courses',
          '/admin/periods',
          '/admin/participation',
          '/admin/audit-logs',
        ],
      );
    });

    test('creates an evaluation period using the API field names', () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          {'success': true},
          onRequest: (options) => request = options,
        ),
      );

      await service.createAdminPeriod(
        academicYear: '2026/2027',
        semester: 'Second',
        startDate: '2026-11-01',
        endDate: '2026-12-01',
        minResponseThreshold: 5,
      );

      expect(request?.method, 'POST');
      expect(request?.path, '/admin/periods');
      expect(request?.data, {
        'academic_year': '2026/2027',
        'semester': 'Second',
        'start_date': '2026-11-01',
        'end_date': '2026-12-01',
        'min_response_threshold': 5,
      });
    });

    test('uses the lifecycle endpoints for evaluation periods', () async {
      final requestedPaths = <String>[];
      final service = ApiService(
        dio: _dioReturning(
          {'success': true},
          onRequest: (options) => requestedPaths.add(options.path),
        ),
      );

      await service.openAdminPeriod(12);
      await service.closeAdminPeriod(12);
      await service.publishAdminPeriod(12);

      expect(requestedPaths, [
        '/admin/periods/12/open',
        '/admin/periods/12/close',
        '/admin/periods/12/publish',
      ]);
    });

    test('uses documented admin CRUD endpoints and filter parameters',
        () async {
      final requests = <RequestOptions>[];
      final service = ApiService(
        dio: _dioReturning(
          {'success': true, 'data': []},
          onRequest: requests.add,
        ),
      );

      await service.getAdminUsers(search: 'Aster', role: 'teacher', page: 2);
      await service.getAdminDepartments(page: 3);
      await service.createAdminUser({'first_name': 'Aster'});
      await service.updateAdminUser(4, {'is_active': false});
      await service.deactivateAdminUser(4);
      await service.createAdminDepartment({'name': 'Science'});
      await service.updateAdminDepartment(6, {'name': 'Applied Science'});
      await service.getAdminCourses(page: 4);
      await service.createAdminCourse({'code': 'CS101'});
      await service.updateAdminCourse(8, {'credits': 4});
      await service.getAdminCriteriaCategories();
      await service.createAdminCriteriaCategory({'name': 'Teaching'});
      await service.updateAdminCriteriaCategory(2, {'weight': 30});
      await service.createAdminCriterion({'statement': 'Prepared'});
      await service.updateAdminCriterion(3, {'is_active': false});
      await service.getAdminAuditLogs(action: 'CREATE', page: 5);
      await service.getAdminEvaluationRatings(page: 6);

      expect(
        requests.map((request) => '${request.method} ${request.path}'),
        [
          'GET /admin/users',
          'GET /admin/departments',
          'POST /admin/users',
          'PUT /admin/users/4',
          'DELETE /admin/users/4',
          'POST /admin/departments',
          'PUT /admin/departments/6',
          'GET /admin/courses',
          'POST /admin/courses',
          'PUT /admin/courses/8',
          'GET /admin/criteria/categories',
          'POST /admin/criteria/categories',
          'PUT /admin/criteria/categories/2',
          'POST /admin/criteria',
          'PUT /admin/criteria/3',
          'GET /admin/audit-logs',
          'GET /admin/evaluation-ratings',
        ],
      );
      expect(requests.first.queryParameters,
          {'search': 'Aster', 'role': 'teacher', 'page': 2});
      expect(requests[1].queryParameters, {'page': 3});
      expect(requests[7].queryParameters, {'page': 4});
      expect(requests[15].queryParameters, {'action': 'CREATE', 'page': 5});
      expect(requests.last.queryParameters, {'page': 6});
    });

    test('downloads admin report bytes and forwards selected filters',
        () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          [1, 2, 3],
          onRequest: (options) => request = options,
        ),
      );

      final report = await service.exportAdminReport(
        type: 'teacher',
        format: 'csv',
        periodId: 7,
        departmentId: 5,
      );

      expect(request?.path, '/reports/export');
      expect(request?.queryParameters, {
        'type': 'teacher',
        'format': 'csv',
        'period_id': 7,
        'department_id': 5,
      });
      expect(report.filename, 'tpe_report_teacher.csv');
      expect(report.bytes, [1, 2, 3]);
    });

    test('submits the selected course assignment and period IDs', () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          {'success': true},
          onRequest: (options) => request = options,
        ),
      );

      await service.submitEvaluation(
        clientUuid: 'evaluation-request',
        evaluationPeriodId: 9,
        courseAssignmentId: 52,
        teacherId: 7,
        courseId: 11,
        evaluatorType: 'student',
        items: [],
      );

      expect(request?.data['evaluation_period_id'], 9);
      expect(request?.data['course_assignment_id'], 52);
    });

    test('submitted evaluations exclude non-submitted statuses', () async {
      final service = ApiService(
        dio: _dioReturning({
          'success': true,
          'data': [
            _submission(id: 1, status: 'submitted'),
            _submission(id: 2, status: 'duplicate'),
          ],
        }),
      );

      final submissions = await service.getSubmittedEvaluations();

      expect(submissions, hasLength(1));
      expect(submissions.single.status, 'submitted');
    });

    test('requests localized notifications and parses the server response',
        () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          {
            'success': true,
            'data': {
              'current_page': 1,
              'data': [
                {
                  'id': 3,
                  'title': 'New result',
                  'body': 'Your results are ready.',
                  'type': 'result_published',
                  'is_read': false,
                },
              ],
            },
          },
          onRequest: (options) => request = options,
        ),
      );

      final notifications = await service.getNotifications('am');

      expect(request?.queryParameters['locale'], 'am');
      expect(notifications, hasLength(1));
      expect(notifications.single.title, 'New result');
      expect(notifications.single.isRead, isFalse);
    });

    test('requests a password reset with the supplied email', () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          {'success': true},
          onRequest: (options) => request = options,
        ),
      );

      await service.requestPasswordReset('person@example.com');

      expect(request?.path, '/auth/password/forgot');
      expect(request?.data, {'email': 'person@example.com'});
    });

    test('resets a password using the emailed token', () async {
      RequestOptions? request;
      final service = ApiService(
        dio: _dioReturning(
          {'success': true},
          onRequest: (options) => request = options,
        ),
      );

      await service.resetPassword(
        email: 'person@example.com',
        token: 'reset-token',
        newPassword: 'new-password',
      );

      expect(request?.path, '/auth/password/reset');
      expect(request?.data, {
        'email': 'person@example.com',
        'token': 'reset-token',
        'password': 'new-password',
        'password_confirmation': 'new-password',
      });
    });

    test('preserves published result periods and parses decimal strings',
        () async {
      final service = ApiService(
        dio: _dioReturning({
          'success': true,
          'data': [
            {
              'period_id': 9,
              'academic_year': '2025/2026',
              'semester': 'Second',
              'overall_score': '84.25',
              'total_weight': 100,
              'categories': [
                {
                  'category_id': 2,
                  'category_name': 'Teaching',
                  'average_score': '4.20',
                  'average_percentage': '84.00',
                  'number_of_responses': 18,
                },
              ],
            },
          ],
        }),
      );

      final results = await service.getMyResults();

      expect(results, hasLength(1));
      expect(results.single.periodId, 9);
      expect(results.single.overallScore, 84.25);
      expect(results.single.categories.single.categoryName, 'Teaching');
      expect(results.single.categories.single.averagePercentage, 84.0);
    });
  });
}
