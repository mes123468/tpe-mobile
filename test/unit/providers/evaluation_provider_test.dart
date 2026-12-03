import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/mock_secure_storage.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/database_helper.dart';

class _FakeApiService extends ApiService {
  final Future<Map<String, dynamic>> Function(String? clientUuid) submit;
  final Map<String, dynamic>? form;
  final Object? formError;
  final List<EvaluationSubmission> submittedSubmissions;
  final Map<String, dynamic>? syncResponse;
  final List<String?> requestedSemesters = [];
  String? submittedClientUuid;
  int? submittedPeriodId;
  int? submittedCourseAssignmentId;
  List<Map<String, dynamic>> syncedEvaluations = [];

  _FakeApiService(
    this.submit, {
    this.form,
    this.submittedSubmissions = const [],
    this.syncResponse,
  })  : formError = null,
        super(dio: Dio());

  _FakeApiService.withFormError(this.submit, this.formError)
      : form = null,
        submittedSubmissions = const [],
        syncResponse = null,
        super(dio: Dio());

  @override
  Future<Map<String, dynamic>> getEvaluationForm({String? semester}) async {
    requestedSemesters.add(semester);
    if (formError != null) throw formError!;
    return form ?? {};
  }

  @override
  Future<Map<String, dynamic>> submitEvaluation({
    required String? clientUuid,
    int? evaluationPeriodId,
    int? courseAssignmentId,
    required int teacherId,
    required int courseId,
    required String evaluatorType,
    String? comments,
    required List<EvaluationItem> items,
  }) {
    submittedClientUuid = clientUuid;
    submittedPeriodId = evaluationPeriodId;
    submittedCourseAssignmentId = courseAssignmentId;
    return submit(clientUuid);
  }

  @override
  Future<List<EvaluationSubmission>> getPendingEvaluations() async => [];

  @override
  Future<List<EvaluationSubmission>> getSubmittedEvaluations() async =>
      submittedSubmissions;

  @override
  Future<Map<String, dynamic>> syncEvaluations(
      List<Map<String, dynamic>> evaluations) async {
    syncedEvaluations = evaluations;
    return syncResponse ?? {'success': true, 'data': []};
  }
}

class _SlowFakeApiService extends _FakeApiService {
  final Completer<Map<String, dynamic>> _syncResponse = Completer();
  int syncCallCount = 0;

  _SlowFakeApiService() : super((_) async => {'success': true});

  @override
  Future<Map<String, dynamic>> syncEvaluations(
      List<Map<String, dynamic>> evaluations) {
    syncCallCount++;
    return _syncResponse.future;
  }

  void completeSync() {
    _syncResponse.complete({'success': true, 'data': []});
  }
}

class _FakeDatabaseHelper extends DatabaseHelper {
  String? savedClientUuid;
  int? savedEvaluationPeriodId;
  int? savedCourseAssignmentId;
  String? savedStatus;
  List<Map<String, dynamic>> offlineRows = [];
  List<Map<String, dynamic>> localDemoRows = [];
  final List<String> deletedClientUuids = [];

  @override
  Future<int> saveOfflineEvaluation({
    required String clientUuid,
    int? evaluationPeriodId,
    int? courseAssignmentId,
    required int teacherId,
    required int courseId,
    required String teacherName,
    required String courseCode,
    required String courseName,
    String? department,
    String? semester,
    required String evaluationType,
    String? comments,
    required List<EvaluationItem> items,
    String status = 'saved_offline',
  }) async {
    savedClientUuid = clientUuid;
    savedEvaluationPeriodId = evaluationPeriodId;
    savedCourseAssignmentId = courseAssignmentId;
    savedStatus = status;
    if (status == 'local_demo') {
      localDemoRows.add({
        'client_uuid': clientUuid,
        'evaluation_period_id': evaluationPeriodId,
        'course_assignment_id': courseAssignmentId,
        'teacher_id': teacherId,
        'course_id': courseId,
        'teacher_name': teacherName,
        'course_code': courseCode,
        'course_name': courseName,
        'department': department,
        'semester': semester,
        'evaluation_type': evaluationType,
        'status': status,
      });
    } else {
      offlineRows.add({
        'client_uuid': clientUuid,
        'evaluation_period_id': evaluationPeriodId,
        'course_assignment_id': courseAssignmentId,
        'teacher_id': teacherId,
        'course_id': courseId,
        'teacher_name': teacherName,
        'course_code': courseCode,
        'course_name': courseName,
        'department': department,
        'semester': semester,
        'evaluation_type': evaluationType,
        'status': status,
        'items_json': jsonEncode(items.map((item) => item.toJson()).toList()),
      });
    }
    return 1;
  }

  @override
  Future<List<Map<String, dynamic>>> getLocalDemoEvaluations() async =>
      localDemoRows;

  @override
  Future<int> countPending() async =>
      savedClientUuid == null || savedStatus == 'local_demo' ? 0 : 1;

  @override
  Future<List<Map<String, dynamic>>> getPendingOfflineEvaluations() async =>
      offlineRows;

  @override
  Future<int> deleteOfflineEvaluation(String clientUuid) async {
    deletedClientUuids.add(clientUuid);
    offlineRows.removeWhere((row) => row['client_uuid'] == clientUuid);
    return 1;
  }

  @override
  Future<int> updateOfflineStatus(String clientUuid, String status) async => 1;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EvaluationProvider', () {
    setUp(() {
      setupMockSecureStorage();
    });

    test('initial state has empty collections', () {
      final provider = EvaluationProvider();
      expect(provider.activePeriod, isNull);
      expect(provider.categories, isEmpty);
      expect(provider.pending, isEmpty);
      expect(provider.myResults, isEmpty);
      expect(provider.isLoading, false);
      expect(provider.error, isNull);
      expect(provider.offlineCount, 0);
    });

    test('clearError resets error message', () {
      final provider = EvaluationProvider();
      provider.clearError();
      expect(provider.error, isNull);
    });

    test('loads sample evaluation data without requesting the API', () async {
      final api = _FakeApiService((_) async => {'success': true});
      final provider = EvaluationProvider(
        api: api,
        database: _FakeDatabaseHelper(),
      );

      await provider.loadLocalDemoData('en');

      expect(provider.isLocalDemo, isTrue);
      expect(provider.activePeriod, isNotNull);
      expect(provider.categories, isNotEmpty);
      expect(provider.evaluationTargets, hasLength(1));
      expect(api.requestedSemesters, isEmpty);
    });

    test('stores demo evaluations locally and never synchronizes them',
        () async {
      final database = _FakeDatabaseHelper();
      final api = _FakeApiService((_) async => {'success': true});
      final provider = EvaluationProvider(api: api, database: database);
      await provider.loadLocalDemoData('en');
      final target = provider.evaluationTargets.single;
      final criterion = provider.categories.first.criteria.first;

      final submitted = await provider.submitEvaluation(
        clientUuid: null,
        evaluationPeriodId: target.evaluationPeriodId,
        teacherId: target.teacherId!,
        courseId: target.courseId!,
        teacherName: target.teacherName,
        courseCode: target.courseCode,
        courseName: target.courseName,
        department: target.department,
        semester: target.semester,
        evaluatorType: 'student',
        items: [EvaluationItem(criterionId: criterion.id, score: 4)],
      );
      final syncResult = await provider.syncPending();

      expect(submitted, isTrue);
      expect(database.savedStatus, 'local_demo');
      expect(database.localDemoRows, hasLength(1));
      expect(provider.evaluationTargets.single.isCompleted, isTrue);
      expect(api.submittedClientUuid, isNull);
      expect(api.syncedEvaluations, isEmpty);
      expect(syncResult['local_only'], isTrue);

      final reopenedProvider = EvaluationProvider(api: api, database: database);
      await reopenedProvider.loadLocalDemoData('en');
      expect(reopenedProvider.evaluationTargets.single.isCompleted, isTrue);
      expect(reopenedProvider.offlineCount, 1);

      await reopenedProvider.loadOfflineCount();
      expect(reopenedProvider.offlineCount, 1);

      await reopenedProvider.loadLocalDemoData('en', semester: 'Second');
      expect(reopenedProvider.evaluationTargets.single.isPending, isTrue);

      final secondTarget = reopenedProvider.evaluationTargets.single;
      await reopenedProvider.submitEvaluation(
        clientUuid: null,
        evaluationPeriodId: secondTarget.evaluationPeriodId,
        teacherId: secondTarget.teacherId!,
        courseId: secondTarget.courseId!,
        teacherName: secondTarget.teacherName,
        courseCode: secondTarget.courseCode,
        courseName: secondTarget.courseName,
        department: secondTarget.department,
        semester: secondTarget.semester,
        evaluatorType: 'student',
        items: [
          EvaluationItem(
            criterionId: reopenedProvider.categories.first.criteria.first.id,
            score: 5,
          ),
        ],
      );
      expect(database.localDemoRows, hasLength(2));

      await reopenedProvider.loadLocalDemoData('en', semester: 'First');
      expect(reopenedProvider.evaluationTargets.single.isCompleted, isTrue);
    });

    test('loads current-period evaluation targets with server IDs', () async {
      final provider = EvaluationProvider(
        api: _FakeApiService(
          (_) async => {'success': true},
          form: {
            'data': {
              'period': {
                'id': 4,
                'academic_year': '2025/2026',
                'semester': 'Second',
                'start_date': '2026-01-01',
                'end_date': '2026-06-30',
              },
              'categories': [],
              'teacher_courses': [
                {
                  'course_id': 11,
                  'course': {
                    'id': 11,
                    'code': 'CS101',
                    'name': 'Computer Science',
                    'department': {
                      'id': 5,
                      'name': 'Computer Science',
                      'college': {
                        'id': 1,
                        'name': 'Technology College',
                      },
                    },
                  },
                  'teachers': [
                    {
                      'id': 7,
                      'name': 'Completed Teacher',
                      'course_assignment_id': 21,
                    },
                    {
                      'id': 8,
                      'name': 'Pending Teacher',
                      'course_assignment_id': 22,
                    },
                    {
                      'id': 7,
                      'name': 'Completed Teacher',
                      'course_assignment_id': 23,
                    },
                  ],
                },
              ],
            },
          },
          submittedSubmissions: [
            EvaluationSubmission(
              id: 20,
              courseAssignmentId: 21,
              teacherId: 7,
              courseId: 11,
              evaluationPeriodId: 4,
              teacherName: 'Completed Teacher',
              courseCode: 'CS101',
              courseName: 'Computer Science',
              evaluationType: 'student',
              status: 'submitted',
            ),
          ],
        ),
        database: _FakeDatabaseHelper(),
      );

      await provider.loadEvaluationForm('en');

      expect(provider.error, isNull);
      expect(provider.hasLoadedForm, isTrue);
      expect(provider.evaluationTargets, hasLength(3));
      final completed = provider.evaluationTargets
          .firstWhere((target) => target.teacherId == 7);
      final pending = provider.evaluationTargets
          .firstWhere((target) => target.teacherId == 8);
      expect(completed.isCompleted, isTrue);
      expect(completed.id, 20);
      expect(pending.isPending, isTrue);
      expect(pending.teacherId, 8);
      expect(pending.courseAssignmentId, 22);
      expect(pending.courseId, 11);
      expect(pending.college, 'Technology College');
      expect(pending.department, 'Computer Science');
      final otherSection = provider.evaluationTargets
          .singleWhere((target) => target.courseAssignmentId == 23);
      expect(otherSection.isPending, isTrue);
    });

    test('loads an empty form when there is no active period', () async {
      final provider = EvaluationProvider(
        api: _FakeApiService(
          (_) async => {'success': true},
          form: {
            'data': {
              'period': null,
              'categories': [],
              'teacher_courses': [],
            },
          },
        ),
        database: _FakeDatabaseHelper(),
      );

      await provider.loadEvaluationForm('en');

      expect(provider.error, isNull);
      expect(provider.activePeriod, isNull);
      expect(provider.evaluationTargets, isEmpty);
      expect(provider.hasLoadedForm, isTrue);
    });

    test('marks a queued offline evaluation as saved instead of reopening it',
        () async {
      final database = _FakeDatabaseHelper();
      final provider = EvaluationProvider(
        api: _FakeApiService(
          (_) async => throw ApiException(
            message: 'Network unavailable',
            isConnectionError: true,
          ),
          form: {
            'data': {
              'period': {
                'id': 4,
                'academic_year': '2025/2026',
                'semester': 'Second',
                'start_date': '2026-01-01',
                'end_date': '2026-06-30',
              },
              'categories': [],
              'teacher_courses': [
                {
                  'course_id': 11,
                  'course': {
                    'id': 11,
                    'code': 'CS101',
                    'name': 'Computer Science',
                  },
                  'teachers': [
                    {'id': 7, 'name': 'Offline Teacher'},
                  ],
                },
              ],
            },
          },
        ),
        database: database,
      );

      await provider.loadEvaluationForm('en');
      final target = provider.evaluationTargets.single;
      final saved = await provider.submitEvaluation(
        clientUuid: null,
        evaluationPeriodId: target.evaluationPeriodId,
        teacherId: target.teacherId!,
        courseId: target.courseId!,
        teacherName: target.teacherName,
        courseCode: target.courseCode,
        courseName: target.courseName,
        semester: target.semester,
        evaluatorType: 'student',
        items: [EvaluationItem(criterionId: 15, score: 4)],
      );

      expect(saved, isTrue);
      expect(database.offlineRows, hasLength(1));
      expect(provider.evaluationTargets.single.status, 'saved_offline');
    });

    test('requests the selected semester from the API', () async {
      final api = _FakeApiService(
        (_) async => {'success': true},
        form: {
          'data': {
            'period': {
              'id': 4,
              'academic_year': '2025/2026',
              'semester': 'First',
              'start_date': '2025-09-01',
              'end_date': '2026-01-31',
            },
            'categories': [],
            'teacher_courses': [],
          },
        },
      );
      final provider = EvaluationProvider(
        api: api,
        database: _FakeDatabaseHelper(),
      );

      await provider.loadEvaluationForm('en', semester: 'First');

      expect(api.requestedSemesters, ['First']);
      expect(provider.activePeriod?.semester, 'First');
    });

    test('treats a missing active period as an empty state, not an error',
        () async {
      final provider = EvaluationProvider(
        api: _FakeApiService.withFormError(
          (_) async => {'success': true},
          ApiException(
            statusCode: 404,
            message: 'No active evaluation period.',
          ),
        ),
        database: _FakeDatabaseHelper(),
      );

      await provider.loadEvaluationForm('en');

      expect(provider.activePeriod, isNull);
      expect(provider.evaluationTargets, isEmpty);
      expect(provider.hasLoadedForm, isTrue);
      expect(provider.error, isNull);
    });

    test('deletes a local copy when the API confirms its UUID is a duplicate',
        () async {
      final database = _FakeDatabaseHelper()
        ..offlineRows = [
          {
            'client_uuid': 'existing-request-uuid',
            'evaluation_period_id': 9,
            'teacher_id': 7,
            'course_id': 11,
            'comments': null,
            'submitted_at': '2026-01-01T10:00:00Z',
            'items_json': jsonEncode([
              {'criterion_id': 15, 'score': 4, 'comment': null},
            ]),
          },
        ];
      final api = _FakeApiService(
        (_) async => {'success': true},
        syncResponse: {
          'success': true,
          'data': [
            {
              'client_uuid': 'existing-request-uuid',
              'status': 'duplicate',
            },
          ],
        },
      );
      final provider = EvaluationProvider(
        api: api,
        database: database,
      );

      await provider.syncPending();

      expect(database.deletedClientUuids, ['existing-request-uuid']);
      expect(database.offlineRows, isEmpty);
      expect(api.syncedEvaluations.single['evaluation_period_id'], 9);
    });

    test('coalesces overlapping offline evaluation sync requests', () async {
      final database = _FakeDatabaseHelper()
        ..offlineRows = [
          {
            'client_uuid': 'queued-request-uuid',
            'evaluation_period_id': 9,
            'teacher_id': 7,
            'course_id': 11,
            'comments': null,
            'submitted_at': '2026-01-01T10:00:00Z',
            'items_json': jsonEncode([
              {'criterion_id': 15, 'score': 4, 'comment': null},
            ]),
          },
        ];
      final api = _SlowFakeApiService();
      final provider = EvaluationProvider(api: api, database: database);

      final firstSync = provider.syncPending();
      final secondSync = provider.syncPending();

      expect(identical(firstSync, secondSync), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(api.syncCallCount, 1);
      api.completeSync();
      await Future.wait([firstSync, secondSync]);
    });

    test('loadActivePeriod notifies listeners', () async {
      final provider = EvaluationProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      // Will fail without network, but should still notify
      await provider.loadActivePeriod();
      expect(notifyCount, greaterThan(0));
    });

    test('loadMyResults notifies listeners', () async {
      final provider = EvaluationProvider();
      var notifyCount = 0;
      provider.addListener(() {
        notifyCount++;
      });

      await provider.loadMyResults();
      expect(notifyCount, greaterThan(0));
    });

    test('successful online submission is not put in offline queue', () async {
      final database = _FakeDatabaseHelper();
      final api = _FakeApiService((_) async => {'success': true});
      final provider = EvaluationProvider(
        api: api,
        database: database,
      );

      final result = await provider.submitEvaluation(
        clientUuid: null,
        evaluationPeriodId: 4,
        teacherId: 1,
        courseId: 2,
        teacherName: 'Teacher',
        courseCode: 'CS101',
        courseName: 'Computer Science',
        evaluatorType: 'student',
        items: [EvaluationItem(criterionId: 1, score: 5)],
      );

      expect(result, isTrue);
      expect(database.savedClientUuid, isNull);
      expect(api.submittedPeriodId, 4);
    });

    test('network failure saves the evaluation for later synchronization',
        () async {
      final database = _FakeDatabaseHelper();
      final api = _FakeApiService(
          (_) async => throw ApiException(message: 'Network error'));
      final provider = EvaluationProvider(api: api, database: database);

      final result = await provider.submitEvaluation(
        clientUuid: '',
        evaluationPeriodId: 4,
        teacherId: 1,
        courseId: 2,
        teacherName: 'Teacher',
        courseCode: 'CS101',
        courseName: 'Computer Science',
        evaluatorType: 'student',
        items: [EvaluationItem(criterionId: 1, score: 5)],
      );

      expect(result, isTrue);
      expect(api.submittedClientUuid, isNotEmpty);
      expect(api.submittedPeriodId, 4);
      expect(database.savedClientUuid, api.submittedClientUuid);
      expect(database.savedEvaluationPeriodId, 4);
    });
  });
}
