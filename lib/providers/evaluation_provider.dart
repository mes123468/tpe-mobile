import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:tpe_mobile/models/criteria_category.dart';
import 'package:tpe_mobile/models/criterion.dart';
import 'package:tpe_mobile/models/evaluation_period.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/models/result.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/database_helper.dart';

class EvaluationProvider extends ChangeNotifier {
  final ApiService _api;
  final DatabaseHelper _db;

  EvaluationProvider({ApiService? api, DatabaseHelper? database})
      : _api = api ?? ApiService(),
        _db = database ?? DatabaseHelper();

  EvaluationPeriod? _activePeriod;
  List<CriteriaCategory> _categories = [];
  List<EvaluationSubmission> _pending = [];
  List<EvaluationSubmission> _submitted = [];
  List<Map<String, dynamic>> _offlineSubmissions = [];
  List<EvaluationSubmission> _evaluationTargets = [];
  List<Map<String, dynamic>> _teacherCourses = [];
  List<PeriodResult> _myResults = [];
  bool _hasLoadedForm = false;
  bool _isLoading = false;
  String? _error;
  int _offlineCount = 0;
  bool _lastSubmissionSavedOffline = false;
  bool _isLocalDemoMode = false;
  String _localDemoLocale = 'en';
  Future<Map<String, dynamic>>? _syncPendingOperation;

  EvaluationPeriod? get activePeriod => _activePeriod;
  List<CriteriaCategory> get categories => _categories;
  List<EvaluationSubmission> get pending => _pending;
  List<EvaluationSubmission> get evaluationTargets => _evaluationTargets;
  List<PeriodResult> get myResults => _myResults;
  bool get hasLoadedForm => _hasLoadedForm;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get offlineCount => _offlineCount;
  bool get lastSubmissionSavedOffline => _lastSubmissionSavedOffline;
  bool get isLocalDemo => _isLocalDemoMode;

  Future<void> loadActivePeriod() async {
    if (_isLocalDemoMode) return;
    try {
      _activePeriod = await _api.getActivePeriod();
    } catch (e) {
      _activePeriod = null;
    }
    notifyListeners();
  }

  Future<void> loadEvaluationForm(String locale, {String? semester}) async {
    if (_isLocalDemoMode) {
      await loadLocalDemoData(locale, semester: semester);
      return;
    }
    _isLoading = true;
    _error = null;
    if (semester != null && _activePeriod?.semester != semester) {
      _activePeriod = null;
      _categories = [];
      _teacherCourses = [];
      _submitted = [];
      _evaluationTargets = [];
    }
    notifyListeners();
    try {
      final data = await _api.getEvaluationForm(semester: semester);
      final payload = data['data'];
      if (payload is! Map) {
        throw ApiException(message: 'Invalid evaluation form response');
      }
      final period = payload['period'];
      if (period != null && period is! Map) {
        throw ApiException(message: 'Evaluation period is missing');
      }
      _activePeriod = period == null
          ? null
          : EvaluationPeriod.fromJson(Map<String, dynamic>.from(period));
      final categories = payload['categories'];
      _categories = (categories is List ? categories : const [])
          .whereType<Map>()
          .map((category) => CriteriaCategory.fromJson(
              Map<String, dynamic>.from(category), locale))
          .toList();
      final teacherCourses = payload['teacher_courses'];
      _teacherCourses = (teacherCourses is List ? teacherCourses : const [])
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      _pending = await _api.getPendingEvaluations();
      _submitted = await _api.getSubmittedEvaluations();
      _offlineSubmissions = await _db.getPendingOfflineEvaluations();
      _rebuildEvaluationTargets();
      _hasLoadedForm = true;
      _error = null;
    } catch (e) {
      if (e is ApiException &&
          e.statusCode == 404 &&
          e.message.toLowerCase().contains('no active evaluation period')) {
        _activePeriod = null;
        _categories = [];
        _teacherCourses = [];
        _submitted = [];
        _evaluationTargets = [];
        _hasLoadedForm = true;
        _error = null;
      } else {
        _error = e.toString();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadLocalDemoData(String locale, {String? semester}) async {
    _isLocalDemoMode = true;
    _localDemoLocale = locale;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _populateLocalDemoData(locale, semester: semester);
      _hasLoadedForm = true;
    } catch (error) {
      _error = 'Unable to load local demo data: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearLocalDemoMode() {
    if (!_isLocalDemoMode) return;
    _isLocalDemoMode = false;
    _hasLoadedForm = false;
    _activePeriod = null;
    _categories = [];
    _pending = [];
    _submitted = [];
    _offlineSubmissions = [];
    _evaluationTargets = [];
    _teacherCourses = [];
    _myResults = [];
    _error = null;
    notifyListeners();
  }

  Future<void> _populateLocalDemoData(String locale, {String? semester}) async {
    const teacherId = -9102;
    const courseId = -9103;
    final currentSemester = semester == 'Second' ? 'Second' : 'First';
    final periodId = currentSemester == 'Second' ? -9104 : -9101;

    _activePeriod = EvaluationPeriod(
      id: periodId,
      academicYear: '2026/2027 (Demo)',
      semester: currentSemester,
      startDate: '2026-10-01',
      endDate: '2027-01-31',
      status: 'open',
      minResponseThreshold: 1,
    );
    _categories = [
      CriteriaCategory(
        id: -9110,
        name: locale == 'am' ? 'የማስተማር ዝግጅት' : 'Teaching and Preparation',
        weight: 50,
        maxScore: 5,
        sortOrder: 1,
        criteria: [
          Criterion(
            id: -9121,
            categoryId: -9110,
            statement: locale == 'am'
                ? 'መምህሩ የትምህርቱን ሐሳቦች በግልጽ ያብራራል።'
                : 'The instructor explains course concepts clearly.',
            maxScore: 5,
            sortOrder: 1,
            isRequired: true,
            isActive: true,
          ),
          Criterion(
            id: -9122,
            categoryId: -9110,
            statement: locale == 'am'
                ? 'መምህሩ ለክፍል በተገቢው ይዘጋጃል።'
                : 'The instructor is prepared for class.',
            maxScore: 5,
            sortOrder: 2,
            isRequired: true,
            isActive: true,
          ),
        ],
      ),
      CriteriaCategory(
        id: -9111,
        name: locale == 'am' ? 'የተማሪ ተሳትፎ' : 'Student Engagement',
        weight: 50,
        maxScore: 5,
        sortOrder: 2,
        criteria: [
          Criterion(
            id: -9123,
            categoryId: -9111,
            statement: locale == 'am'
                ? 'መምህሩ የተማሪዎችን ተሳትፎ ያበረታታል።'
                : 'The instructor encourages student participation.',
            maxScore: 5,
            sortOrder: 1,
            isRequired: true,
            isActive: true,
          ),
          Criterion(
            id: -9124,
            categoryId: -9111,
            statement: locale == 'am'
                ? 'መምህሩ ጠቃሚ ግብረመልስ ይሰጣል።'
                : 'The instructor provides useful feedback.',
            maxScore: 5,
            sortOrder: 2,
            isRequired: true,
            isActive: true,
          ),
        ],
      ),
    ];

    final savedDemos = await _db.getLocalDemoEvaluations();
    final isCompleted = savedDemos.any((row) =>
        _asInt(row['evaluation_period_id']) == periodId &&
        _asInt(row['teacher_id']) == teacherId &&
        _asInt(row['course_id']) == courseId);
    final target = EvaluationSubmission(
      evaluationPeriodId: periodId,
      teacherId: teacherId,
      courseId: courseId,
      teacherName: locale == 'am' ? 'ምሳሌ መምህር' : 'Sample Instructor',
      courseCode: 'DEMO-101',
      courseName: locale == 'am' ? 'የማሳያ ኮርስ' : 'Sample Course',
      college: locale == 'am' ? 'የሙከራ ኮሌጅ' : 'Sample College',
      department: locale == 'am' ? 'የሙከራ ክፍል' : 'Sample Department',
      semester: currentSemester,
      evaluationType: 'student',
      status: isCompleted ? 'submitted' : 'pending',
    );
    _evaluationTargets = [target];
    _pending = isCompleted ? [] : [target];
    _submitted = isCompleted ? [target] : [];
    _teacherCourses = [];
    _myResults = [];
    _offlineCount = savedDemos.length;
  }

  Future<void> loadPendingEvaluations() async {
    if (_isLocalDemoMode) {
      await loadLocalDemoData(_localDemoLocale);
      return;
    }
    try {
      _pending = await _api.getPendingEvaluations();
      _submitted = await _api.getSubmittedEvaluations();
      _offlineSubmissions = await _db.getPendingOfflineEvaluations();
      _rebuildEvaluationTargets();
    } catch (e) {
      _error = e.toString();
    }
    try {
      _offlineCount = await _db.countPending();
    } catch (e) {
      _offlineCount = 0;
    }
    notifyListeners();
  }

  Future<void> loadOfflineCount() async {
    try {
      _offlineCount = _isLocalDemoMode
          ? (await _db.getLocalDemoEvaluations()).length
          : await _db.countPending();
    } catch (e) {
      _error = e.toString();
    }
    notifyListeners();
  }

  Future<void> loadMyResults() async {
    if (_isLocalDemoMode) {
      _myResults = [];
      _error = null;
      notifyListeners();
      return;
    }
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _myResults = await _api.getMyResults();
    } catch (e) {
      _myResults = [];
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> submitEvaluation({
    required String? clientUuid,
    int? evaluationPeriodId,
    int? courseAssignmentId,
    required int teacherId,
    required int courseId,
    required String teacherName,
    required String courseCode,
    required String courseName,
    String? department,
    String? semester,
    required String evaluatorType,
    String? comments,
    required List<EvaluationItem> items,
  }) async {
    final suppliedUuid = clientUuid?.trim();
    final submissionUuid = suppliedUuid == null || suppliedUuid.isEmpty
        ? _createClientUuid()
        : suppliedUuid;
    _isLoading = true;
    _error = null;
    _lastSubmissionSavedOffline = false;
    notifyListeners();
    try {
      if (_isLocalDemoMode) {
        await _db.saveOfflineEvaluation(
          clientUuid: submissionUuid,
          evaluationPeriodId: evaluationPeriodId,
          courseAssignmentId: courseAssignmentId,
          teacherId: teacherId,
          courseId: courseId,
          teacherName: teacherName,
          courseCode: courseCode,
          courseName: courseName,
          department: department,
          semester: semester,
          evaluationType: evaluatorType,
          comments: comments,
          items: items,
          status: 'local_demo',
        );
        await _populateLocalDemoData(_localDemoLocale,
            semester: _activePeriod?.semester);
        _lastSubmissionSavedOffline = false;
        _error = null;
        return true;
      }
      await _api.submitEvaluation(
        clientUuid: submissionUuid,
        evaluationPeriodId: evaluationPeriodId,
        courseAssignmentId: courseAssignmentId,
        teacherId: teacherId,
        courseId: courseId,
        evaluatorType: evaluatorType,
        comments: comments,
        items: items,
      );
      _error = null;
      await loadPendingEvaluations();
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == null) {
        try {
          await _db.saveOfflineEvaluation(
            clientUuid: submissionUuid,
            evaluationPeriodId: evaluationPeriodId,
            courseAssignmentId: courseAssignmentId,
            teacherId: teacherId,
            courseId: courseId,
            teacherName: teacherName,
            courseCode: courseCode,
            courseName: courseName,
            department: department,
            semester: semester,
            evaluationType: evaluatorType,
            comments: comments,
            items: items,
          );
          _offlineCount = await _db.countPending();
          _offlineSubmissions = await _db.getPendingOfflineEvaluations();
          _rebuildEvaluationTargets();
          _lastSubmissionSavedOffline = true;
          _error = null;
          return true;
        } catch (storageError) {
          _error = 'Unable to save evaluation offline: $storageError';
          return false;
        }
      }
      _error = e.message;
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> syncPending() {
    if (_isLocalDemoMode) {
      return Future.value({
        'success': true,
        'data': <dynamic>[],
        'local_only': true,
      });
    }
    final existingOperation = _syncPendingOperation;
    if (existingOperation != null) return existingOperation;

    late final Future<Map<String, dynamic>> operation;
    operation = _syncPendingInternal().whenComplete(() {
      if (identical(_syncPendingOperation, operation)) {
        _syncPendingOperation = null;
      }
    });
    _syncPendingOperation = operation;
    return operation;
  }

  Future<Map<String, dynamic>> _syncPendingInternal() async {
    final pending = await _db.getPendingOfflineEvaluations();
    final toSync = pending.map((row) {
      final items = (jsonDecode(row['items_json'] as String) as List)
          .map((e) => EvaluationItem(
                criterionId: e['criterion_id'] as int,
                score: e['score'] as int,
                comment: e['comment'] as String?,
              ))
          .toList();
      return {
        'client_uuid': row['client_uuid'] as String,
        'evaluation_period_id': row['evaluation_period_id'] as int?,
        'course_assignment_id': row['course_assignment_id'] as int?,
        'teacher_id': row['teacher_id'] as int,
        'course_id': row['course_id'] as int,
        'comments': row['comments'] as String?,
        'submitted_at': row['submitted_at'] as String?,
        'items': items.map((e) => e.toJson()).toList(),
      };
    }).toList();

    if (toSync.isEmpty) return {'success': true, 'results': []};

    final result = await _api.syncEvaluations(toSync);
    final results = (result['data'] as List? ?? []);

    for (final r in results) {
      final uuid = r['client_uuid'] as String?;
      final status = r['status'] as String?;
      if (uuid != null) {
        if (status == 'submitted' || status == 'duplicate') {
          await _db.deleteOfflineEvaluation(uuid);
        } else if (status != null) {
          await _db.updateOfflineStatus(uuid, status);
        }
      }
    }

    await loadPendingEvaluations();
    return result;
  }

  void _rebuildEvaluationTargets() {
    final periodId = _activePeriod?.id;
    if (periodId == null) {
      _evaluationTargets = [];
      return;
    }

    final completedAssignmentIds = _submitted
        .where((submission) =>
            submission.isCompleted &&
            submission.evaluationPeriodId == periodId &&
            submission.courseAssignmentId != null)
        .map((submission) => submission.courseAssignmentId!)
        .toSet();
    final completedPairs = _submitted
        .where((submission) =>
            submission.isCompleted &&
            submission.evaluationPeriodId == periodId &&
            submission.courseAssignmentId == null &&
            submission.teacherId != null &&
            submission.courseId != null)
        .map((submission) => '${submission.teacherId}:${submission.courseId}')
        .toSet();
    final offlineAssignmentIds = _offlineSubmissions
        .where((submission) =>
            _asInt(submission['evaluation_period_id']) == periodId &&
            _asInt(submission['course_assignment_id']) != null)
        .map((submission) => _asInt(submission['course_assignment_id'])!)
        .toSet();
    final offlinePairs = _offlineSubmissions
        .where((submission) =>
            _asInt(submission['evaluation_period_id']) == periodId &&
            _asInt(submission['course_assignment_id']) == null &&
            _asInt(submission['teacher_id']) != null &&
            _asInt(submission['course_id']) != null)
        .map((submission) =>
            '${_asInt(submission['teacher_id'])}:${_asInt(submission['course_id'])}')
        .toSet();
    final targets = <EvaluationSubmission>[];

    for (final entry in _teacherCourses) {
      final rawCourse = entry['course'];
      if (rawCourse is! Map) continue;
      final course = Map<String, dynamic>.from(rawCourse);
      final courseId = _asInt(entry['course_id']) ?? _asInt(course['id']);
      if (courseId == null) continue;

      final department = course['department'];
      final departmentName =
          department is Map ? department['name'] as String? : null;
      final college = department is Map ? department['college'] : null;
      final collegeName = college is Map ? college['name'] as String? : null;
      final teachers = entry['teachers'];
      if (teachers is! List) continue;

      for (final rawTeacher in teachers.whereType<Map>()) {
        final teacher = Map<String, dynamic>.from(rawTeacher);
        final teacherId = _asInt(teacher['id']);
        if (teacherId == null) continue;
        final courseAssignmentId = _asInt(teacher['course_assignment_id']) ??
            _asInt(entry['course_assignment_id']) ??
            _asInt(entry['assignment_id']);
        final isCompleted = courseAssignmentId == null
            ? completedPairs.contains('$teacherId:$courseId')
            : completedAssignmentIds.contains(courseAssignmentId);
        final isSavedOffline = courseAssignmentId == null
            ? offlinePairs.contains('$teacherId:$courseId')
            : offlineAssignmentIds.contains(courseAssignmentId);
        final submission = _submitted.where((item) =>
            item.teacherId == teacherId &&
            item.courseId == courseId &&
            item.evaluationPeriodId == periodId &&
            (courseAssignmentId == null ||
                item.courseAssignmentId == courseAssignmentId) &&
            item.isCompleted);
        targets.add(EvaluationSubmission(
          id: submission.isEmpty ? null : submission.first.id,
          courseAssignmentId: courseAssignmentId,
          teacherId: teacherId,
          courseId: courseId,
          evaluationPeriodId: periodId,
          teacherName: teacher['name'] as String? ?? '',
          courseCode: course['code'] as String? ?? '',
          courseName: course['name'] as String? ?? '',
          college: collegeName,
          department: departmentName,
          semester: _activePeriod?.semester,
          evaluationType: 'student',
          status: isCompleted
              ? 'submitted'
              : isSavedOffline
                  ? 'saved_offline'
                  : 'pending',
        ));
      }
    }

    _evaluationTargets = targets;
  }

  int? _asInt(dynamic value) => value is num ? value.toInt() : null;

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

String _createClientUuid() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final value =
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
}
