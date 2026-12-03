import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tpe_mobile/models/auth_user.dart';
import 'package:tpe_mobile/models/evaluation_period.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/models/notification.dart';
import 'package:tpe_mobile/models/result.dart';
import 'package:tpe_mobile/services/database_helper.dart';
import 'package:tpe_mobile/services/secure_storage.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final bool isConnectionError;
  ApiException(
      {this.statusCode, required this.message, this.isConnectionError = false});
  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, message: $message)';
}

class AdminReportDownload {
  const AdminReportDownload({required this.filename, required this.bytes});

  final String filename;
  final Uint8List bytes;
}

class PendingApiServerChangeException implements Exception {
  const PendingApiServerChangeException();
}

class ApiService {
  static const String _baseUrlOverride =
      String.fromEnvironment('TPE_API_BASE_URL');
  static const String _productionApiBaseUrl =
      'https://wcu-durame-tpe-api.onrender.com/api/v1';
  static const String _baseUrlPreferenceKey = 'tpe_api_base_url';
  static const String _missingApiBaseUrlMessage = 'API_BASE_URL_NOT_CONFIGURED';
  static String? _configuredBaseUrl;

  final Dio _dio;
  final ApiResponseCache _cache;

  static String get baseUrl => _configuredBaseUrl ?? _defaultBaseUrl;

  static String get _defaultBaseUrl {
    if (_baseUrlOverride.isEmpty) {
      if (kReleaseMode) return _productionApiBaseUrl;
      final host = defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : '127.0.0.1';
      return 'http://$host:3000/api/v1';
    }
    return normalizeBaseUrl(_baseUrlOverride, requireHttps: kReleaseMode) ?? '';
  }

  static String? normalizeBaseUrl(String value,
      {bool requireHttps = kReleaseMode}) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasScheme ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        (requireHttps && uri.scheme.toLowerCase() != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }

    var path = uri.path
        .replaceAll(RegExp(r'/+'), '/')
        .replaceFirst(RegExp(r'/+$'), '');
    while (path.endsWith('/api/v1/api/v1')) {
      path = path.substring(0, path.length - '/api/v1'.length);
    }
    if (path.isEmpty) {
      path = '/api/v1';
    } else if (!path.endsWith('/api/v1')) {
      return null;
    }

    return uri.replace(path: path).toString();
  }

  static Future<void> loadConfiguredBaseUrl() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString(_baseUrlPreferenceKey);
    final normalized = saved == null
        ? null
        : normalizeBaseUrl(saved, requireHttps: kReleaseMode);
    if (normalized == null) {
      if (saved != null) await preferences.remove(_baseUrlPreferenceKey);
      _configuredBaseUrl = null;
      return;
    }
    _configuredBaseUrl = normalized;
  }

  static Future<void> saveBaseUrl(String value,
      {DatabaseHelper? database}) async {
    final normalized = normalizeBaseUrl(value, requireHttps: kReleaseMode);
    if (normalized == null) {
      throw const FormatException(
          'Enter a valid API URL ending in /api/v1; production builds require HTTPS.');
    }

    await _prepareForApiServerChange(normalized, database: database);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_baseUrlPreferenceKey, normalized);
    _configuredBaseUrl = normalized;
  }

  static Future<void> clearSavedBaseUrl({DatabaseHelper? database}) async {
    await _prepareForApiServerChange(_defaultBaseUrl, database: database);
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_baseUrlPreferenceKey);
    _configuredBaseUrl = null;
  }

  static Future<void> _prepareForApiServerChange(String nextBaseUrl,
      {DatabaseHelper? database}) async {
    if (nextBaseUrl == baseUrl) return;

    final localDatabase = database ?? DatabaseHelper();
    if (await localDatabase.countPending() > 0) {
      throw const PendingApiServerChangeException();
    }

    await SecureStorage.clearToken();
    await SecureStorage.deleteUser();
    await SecureStorage.clearOfflineCredentials();
    await SecureStorage.deleteClientUuid();
    await localDatabase.clearApiResponseCache();
  }

  ApiService({Dio? dio, ApiResponseCache? cache})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json'
              },
            )),
        _cache = cache ?? DatabaseHelper() {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final configuredBaseUrl = baseUrl;
        if (configuredBaseUrl.isEmpty) {
          return handler.reject(DioException(
            requestOptions: options,
            message: _missingApiBaseUrlMessage,
          ));
        }
        options.baseUrl = configuredBaseUrl;
        final token = await SecureStorage.readToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        } else {
          options.headers.remove('Authorization');
        }
        return handler.next(options);
      },
      onResponse: (response, handler) async {
        final statusCode = response.statusCode;
        if (response.requestOptions.method == 'GET' &&
            statusCode != null &&
            statusCode >= 200 &&
            statusCode < 300) {
          try {
            await _cache.saveApiResponse(
              _apiResponseCacheKey(response.requestOptions),
              jsonEncode(response.data),
            );
          } catch (error) {
            debugPrint('Unable to cache API response: $error');
          }
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        if (_isConnectionFailure(error) &&
            error.requestOptions.method == 'GET') {
          try {
            final cached = await _cache
                .getApiResponse(_apiResponseCacheKey(error.requestOptions));
            if (cached != null) {
              handler.resolve(Response<dynamic>(
                requestOptions: error.requestOptions,
                data: jsonDecode(cached),
                statusCode: 200,
                extra: const {'offline_cache': true},
              ));
              return;
            }
          } catch (cacheError) {
            debugPrint('Unable to read cached API response: $cacheError');
          }
        }
        handler.next(error);
      },
    ));
  }

  bool _isConnectionFailure(DioException error) {
    return error.response == null &&
        (const {
              DioExceptionType.connectionError,
              DioExceptionType.connectionTimeout,
              DioExceptionType.receiveTimeout,
              DioExceptionType.sendTimeout,
            }.contains(error.type) ||
            error.error is SocketException ||
            error.error is TimeoutException);
  }

  String _apiResponseCacheKey(RequestOptions options) {
    final authorization = options.headers['Authorization']?.toString() ?? '';
    final cacheIdentity = '${options.uri}|$authorization';
    var fingerprint = 0xcbf29ce484222325;
    for (final codeUnit in cacheIdentity.codeUnits) {
      fingerprint =
          ((fingerprint ^ codeUnit) * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return fingerprint.toRadixString(16);
  }

  Future<void> clearCachedResponses() => _cache.clearApiResponseCache();

  Future<void> setToken(String? token) async {
    await SecureStorage.writeToken(token);
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final res = await _dio
          .post('/auth/login', data: {'email': email, 'password': password});
      return _decodeMap(res.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<AuthUser> me() async {
    try {
      final res = await _dio.get('/auth/me');
      final data = _decodeMap(res.data);
      final token = await SecureStorage.readToken() ?? '';
      return AuthUser.fromJson(data['data']['user'], token);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } finally {
      await clearToken();
    }
  }

  Future<void> clearToken() async {
    await SecureStorage.deleteToken();
  }

  Future<EvaluationPeriod?> getActivePeriod() async {
    try {
      final res = await _dio.get('/periods/active');
      final data = _decodeMap(res.data);
      final period = data['data'];
      if (period == null) return null;
      if (period is! Map) {
        throw ApiException(
            message: 'Invalid active evaluation period response');
      }
      return EvaluationPeriod.fromJson(Map<String, dynamic>.from(period));
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> getEvaluationForm({String? semester}) async {
    try {
      final res = await _dio.get(
        '/evaluations/form',
        queryParameters: semester == null ? null : {'semester': semester},
      );
      return _decodeMap(res.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<EvaluationSubmission>> getPendingEvaluations() async {
    try {
      final response = await _dio.get('/evaluations/pending');
      return _decodeSubmissions(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<EvaluationSubmission>> getSubmittedEvaluations() async {
    try {
      final res = await _dio.get('/evaluations/submitted');
      return _decodeSubmissions(res.data)
          .where((submission) => submission.isCompleted)
          .toList();
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> submitEvaluation({
    required String? clientUuid,
    int? evaluationPeriodId,
    int? courseAssignmentId,
    required int teacherId,
    required int courseId,
    required String evaluatorType,
    String? comments,
    required List<EvaluationItem> items,
  }) async {
    try {
      final res = await _dio.post('/evaluations', data: {
        'client_uuid': clientUuid,
        'evaluation_period_id': evaluationPeriodId,
        'course_assignment_id': courseAssignmentId,
        'teacher_id': teacherId,
        'course_id': courseId,
        'evaluator_type': evaluatorType,
        'comments': comments,
        'items': items.map((e) => e.toJson()).toList(),
      });
      return _decodeMap(res.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> syncEvaluations(
      List<Map<String, dynamic>> evaluations) async {
    try {
      final res = await _dio
          .post('/evaluations/sync', data: {'evaluations': evaluations});
      return _decodeMap(res.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<PeriodResult>> getMyResults() async {
    try {
      final res = await _dio.get('/results/me');
      final data = _decodeMap(res.data);
      final rawPeriods = data['data'];
      if (rawPeriods is! List) return [];
      final periods = rawPeriods.whereType<Map>().map((rawPeriod) {
        final period = Map<String, dynamic>.from(rawPeriod);
        final rawCategories = period['categories'];
        final categories = (rawCategories is List ? rawCategories : const [])
            .whereType<Map>()
            .map((rawCategory) {
          final category = Map<String, dynamic>.from(rawCategory);
          return ResultCategory(
            categoryId: _asInt(category['category_id']),
            categoryName: category['category_name']?.toString(),
            averageScore: _asDouble(category['average_score']) ?? 0,
            averagePercentage: _asDouble(category['average_percentage']) ?? 0,
            numberOfResponses: _asInt(category['number_of_responses']) ?? 0,
          );
        }).toList();
        return PeriodResult(
          periodId: _asInt(period['period_id']) ?? _asInt(period['id']) ?? 0,
          academicYear: period['academic_year']?.toString() ?? '',
          semester: period['semester']?.toString() ?? '',
          overallScore: _asDouble(period['overall_score']) ?? 0,
          totalWeight: _asInt(period['total_weight']) ?? 0,
          categories: categories,
        );
      }).toList()
        ..sort((first, second) => second.periodId.compareTo(first.periodId));
      return periods;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> getAdminUsers({
    String? search,
    String? role,
    int? departmentId,
    int? page,
  }) =>
      _getAdminResource('/admin/users', queryParameters: {
        if (search?.isNotEmpty == true) 'search': search,
        if (role?.isNotEmpty == true) 'role': role,
        if (departmentId != null) 'department_id': departmentId,
        if (page != null) 'page': page,
      });

  Future<Map<String, dynamic>> createAdminUser(Map<String, dynamic> user) =>
      _postAdminResource('/admin/users', user);

  Future<Map<String, dynamic>> updateAdminUser(
          int userId, Map<String, dynamic> user) =>
      _putAdminResource('/admin/users/$userId', user);

  Future<Map<String, dynamic>> deactivateAdminUser(int userId) =>
      _deleteAdminResource('/admin/users/$userId');

  Future<Map<String, dynamic>> getAdminColleges() =>
      _getAdminResource('/admin/colleges');

  Future<Map<String, dynamic>> getAdminDepartments(
          {String? search, int? page}) =>
      _getAdminResource('/admin/departments', queryParameters: {
        if (search?.isNotEmpty == true) 'search': search,
        if (page != null) 'page': page,
      });

  Future<Map<String, dynamic>> createAdminDepartment(
          Map<String, dynamic> department) =>
      _postAdminResource('/admin/departments', department);

  Future<Map<String, dynamic>> updateAdminDepartment(
          int departmentId, Map<String, dynamic> department) =>
      _putAdminResource('/admin/departments/$departmentId', department);

  Future<Map<String, dynamic>> getAdminCourses({
    String? search,
    int? departmentId,
    int? page,
  }) =>
      _getAdminResource('/admin/courses', queryParameters: {
        if (search?.isNotEmpty == true) 'search': search,
        if (departmentId != null) 'department_id': departmentId,
        if (page != null) 'page': page,
      });

  Future<Map<String, dynamic>> createAdminCourse(Map<String, dynamic> course) =>
      _postAdminResource('/admin/courses', course);

  Future<Map<String, dynamic>> updateAdminCourse(
          int courseId, Map<String, dynamic> course) =>
      _putAdminResource('/admin/courses/$courseId', course);

  Future<Map<String, dynamic>> getAdminCriteriaCategories() =>
      _getAdminResource('/admin/criteria/categories');

  Future<Map<String, dynamic>> createAdminCriteriaCategory(
          Map<String, dynamic> category) =>
      _postAdminResource('/admin/criteria/categories', category);

  Future<Map<String, dynamic>> updateAdminCriteriaCategory(
          int categoryId, Map<String, dynamic> category) =>
      _putAdminResource('/admin/criteria/categories/$categoryId', category);

  Future<Map<String, dynamic>> createAdminCriterion(
          Map<String, dynamic> criterion) =>
      _postAdminResource('/admin/criteria', criterion);

  Future<Map<String, dynamic>> updateAdminCriterion(
          int criterionId, Map<String, dynamic> criterion) =>
      _putAdminResource('/admin/criteria/$criterionId', criterion);

  Future<Map<String, dynamic>> getAdminPeriods() =>
      _getAdminResource('/admin/periods');

  Future<Map<String, dynamic>> createAdminPeriod({
    required String academicYear,
    required String semester,
    required String startDate,
    required String endDate,
    required int minResponseThreshold,
  }) =>
      _postAdminResource('/admin/periods', {
        'academic_year': academicYear,
        'semester': semester,
        'start_date': startDate,
        'end_date': endDate,
        'min_response_threshold': minResponseThreshold,
      });

  Future<Map<String, dynamic>> openAdminPeriod(int periodId) =>
      _postAdminResource('/admin/periods/$periodId/open');

  Future<Map<String, dynamic>> closeAdminPeriod(int periodId) =>
      _postAdminResource('/admin/periods/$periodId/close');

  Future<Map<String, dynamic>> publishAdminPeriod(int periodId) =>
      _postAdminResource('/admin/periods/$periodId/publish');

  Future<Map<String, dynamic>> getAdminParticipation() =>
      _getAdminResource('/admin/participation');

  Future<Map<String, dynamic>> getAdminAuditLogs({
    String? action,
    String? tableName,
    int? page,
  }) =>
      _getAdminResource('/admin/audit-logs', queryParameters: {
        if (action?.isNotEmpty == true) 'action': action,
        if (tableName?.isNotEmpty == true) 'table_name': tableName,
        if (page != null) 'page': page,
      });

  Future<Map<String, dynamic>> getAdminEvaluationRatings({int? page}) =>
      _getAdminResource('/admin/evaluation-ratings', queryParameters: {
        if (page != null) 'page': page,
      });

  Future<AdminReportDownload> exportAdminReport({
    required String type,
    required String format,
    int? periodId,
    int? departmentId,
    int? teacherId,
    int? courseId,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        '/reports/export',
        queryParameters: {
          'type': type,
          'format': format,
          if (periodId != null) 'period_id': periodId,
          if (departmentId != null) 'department_id': departmentId,
          if (teacherId != null) 'teacher_id': teacherId,
          if (courseId != null) 'course_id': courseId,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      final contentDisposition =
          response.headers.value('content-disposition') ?? '';
      final filename = RegExp(r'filename="?([^";]+)"?')
              .firstMatch(contentDisposition)
              ?.group(1) ??
          'tpe_report_$type.${format == 'csv' ? 'csv' : 'pdf'}';
      final data = response.data;
      if (data == null) {
        throw ApiException(message: 'The report response was empty.');
      }
      return AdminReportDownload(
        filename: filename,
        bytes: data is Uint8List ? data : Uint8List.fromList(data),
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<Map<String, dynamic>>> getSharedFiles({
    bool sent = false,
  }) async {
    try {
      final response = await _dio.get(sent ? '/files/sent' : '/files/inbox');
      final data = _decodeMap(response.data);
      return _decodeList(data['data'])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> uploadSharedFile({
    required String filename,
    required List<int> bytes,
    String? title,
    String? description,
    String? recipientType,
    int? recipientId,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        if (title?.trim().isNotEmpty == true) 'title': title!.trim(),
        if (description?.trim().isNotEmpty == true)
          'description': description!.trim(),
        if (recipientType != null) 'recipient_type': recipientType,
        if (recipientId != null) 'recipient_id': recipientId,
      });
      final response = await _dio.post('/files/upload', data: form);
      return _decodeMap(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<AdminReportDownload> downloadSharedFile(
    int id,
    String fallbackFilename,
  ) async {
    try {
      final response = await _dio.get<List<int>>(
        '/files/$id/download',
        options: Options(responseType: ResponseType.bytes),
      );
      final disposition = response.headers.value('content-disposition') ?? '';
      final filename = RegExp(r'filename="?([^;"]+)"?')
              .firstMatch(disposition)
              ?.group(1)
              ?.replaceAll('"', '') ??
          fallbackFilename;
      final data = response.data;
      if (data == null) {
        throw ApiException(message: 'The file download was empty.');
      }
      return AdminReportDownload(
        filename: Uri.decodeComponent(filename),
        bytes: data is Uint8List ? data : Uint8List.fromList(data),
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> deleteSharedFile(int id) async {
    try {
      await _dio.delete('/files/$id');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> _getAdminResource(String path,
      {Map<String, dynamic>? queryParameters}) async {
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return _decodeMap(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> _postAdminResource(String path,
      [Map<String, dynamic>? data]) async {
    try {
      final response = await _dio.post(path, data: data);
      return _decodeMap(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> _putAdminResource(
      String path, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put(path, data: data);
      return _decodeMap(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> _deleteAdminResource(String path) async {
    try {
      final response = await _dio.delete(path);
      return _decodeMap(response.data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<AppNotification>> getNotifications(String locale) async {
    try {
      final res =
          await _dio.get('/notifications', queryParameters: {'locale': locale});
      final data = _decodeMap(res.data);
      return _decodeList(data['data'])
          .whereType<Map>()
          .map((n) =>
              AppNotification.fromJson(Map<String, dynamic>.from(n), locale))
          .toList();
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> markNotificationRead(int id) async {
    try {
      await _dio.post('/notifications/$id/read');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> registerFcmToken(String token, String platform) async {
    try {
      await _dio.post('/devices/fcm-token', data: {
        'token': token,
        'platform': platform,
      });
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> unregisterFcmToken(String token) async {
    try {
      await _dio.delete('/devices/fcm-token', data: {'token': token});
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> changePassword(
      {required String currentPassword, required String newPassword}) async {
    try {
      await _dio.put('/auth/password', data: {
        'current_password': currentPassword,
        'password': newPassword,
        'password_confirmation': newPassword,
      });
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> requestPasswordReset(String email) async {
    try {
      await _dio.post('/auth/password/forgot', data: {'email': email});
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    try {
      await _dio.post('/auth/password/reset', data: {
        'email': email,
        'token': token,
        'password': newPassword,
        'password_confirmation': newPassword,
      });
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  ApiException _handleError(DioException e) {
    if (e.message == _missingApiBaseUrlMessage) {
      return ApiException(
          message:
              'No API server is configured. Enter a valid HTTPS server URL ending in /api/v1 in Server settings.');
    }
    if (e.response != null) {
      final data = e.response?.data;
      String msg = 'Request failed';
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
      }
      return ApiException(statusCode: e.response?.statusCode, message: msg);
    }
    return ApiException(
      message:
          'Unable to reach the API server at ${e.requestOptions.baseUrl}. Verify that the server is running and accessible from this phone, then check Server settings.',
      isConnectionError: _isConnectionFailure(e),
    );
  }

  Map<String, dynamic> _decodeMap(dynamic body) {
    try {
      final decoded = body is String ? jsonDecode(body) : body;
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw ApiException(message: 'Invalid server response');
    }
    throw ApiException(message: 'Invalid server response');
  }

  List<EvaluationSubmission> _decodeSubmissions(dynamic body) {
    final submissions = _decodeList(_decodeMap(body)['data']);
    return submissions
        .whereType<Map>()
        .map((submission) => EvaluationSubmission.fromJson(
            Map<String, dynamic>.from(submission)))
        .toList();
  }

  List<dynamic> _decodeList(dynamic value) {
    if (value is List) return value;
    if (value is Map && value['data'] is List) {
      return value['data'] as List;
    }
    return [];
  }

  int? _asInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value');

  double? _asDouble(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value');
}
