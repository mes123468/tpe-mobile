import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';

abstract interface class ApiResponseCache {
  Future<String?> getApiResponse(String key);
  Future<void> saveApiResponse(String key, String response);
  Future<void> clearApiResponseCache();
}

class DatabaseHelper implements ApiResponseCache {
  static Database? _db;

  static const String _tableSubmissions = 'offline_evaluations';
  static const String _tableApiCache = 'api_response_cache';

  Future<Database> get db async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'tpe_offline.db');
    return await openDatabase(
      path,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableSubmissions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            client_uuid TEXT UNIQUE,
            evaluation_period_id INTEGER,
            course_assignment_id INTEGER,
            teacher_id INTEGER,
            course_id INTEGER,
            teacher_name TEXT,
            course_code TEXT,
            course_name TEXT,
            department TEXT,
            semester TEXT,
            evaluation_type TEXT,
            status TEXT,
            submitted_at TEXT,
            items_json TEXT,
            comments TEXT,
            created_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE $_tableApiCache (
            cache_key TEXT PRIMARY KEY,
            response_json TEXT NOT NULL,
            cached_at TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
              'ALTER TABLE $_tableSubmissions ADD COLUMN evaluation_period_id INTEGER');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE $_tableApiCache (
              cache_key TEXT PRIMARY KEY,
              response_json TEXT NOT NULL,
              cached_at TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 4) {
          await db.execute(
              'ALTER TABLE $_tableSubmissions ADD COLUMN course_assignment_id INTEGER');
        }
      },
    );
  }

  @override
  Future<String?> getApiResponse(String key) async {
    final database = await db;
    final rows = await database.query(
      _tableApiCache,
      columns: ['response_json'],
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['response_json'] as String;
  }

  @override
  Future<void> saveApiResponse(String key, String response) async {
    final database = await db;
    await database.insert(
      _tableApiCache,
      {
        'cache_key': key,
        'response_json': response,
        'cached_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await database.rawDelete('''
      DELETE FROM $_tableApiCache
      WHERE cache_key NOT IN (
        SELECT cache_key FROM $_tableApiCache
        ORDER BY cached_at DESC LIMIT 100
      )
    ''');
  }

  @override
  Future<void> clearApiResponseCache() async {
    final database = await db;
    await database.delete(_tableApiCache);
  }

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
    final database = await db;
    final itemsJson = jsonEncode(items.map((e) => e.toJson()).toList());
    return await database.insert(_tableSubmissions, {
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
      'submitted_at': DateTime.now().toIso8601String(),
      'items_json': itemsJson,
      'comments': comments,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getPendingOfflineEvaluations() async {
    final database = await db;
    return await database.query(
      _tableSubmissions,
      where: "status IN ('saved_offline','synchronizing')",
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getLocalDemoEvaluations() async {
    final database = await db;
    return await database.query(
      _tableSubmissions,
      where: "status = 'local_demo'",
      orderBy: 'created_at DESC',
    );
  }

  Future<int> updateOfflineStatus(String clientUuid, String status) async {
    final database = await db;
    return await database.update(
      _tableSubmissions,
      {'status': status},
      where: 'client_uuid = ?',
      whereArgs: [clientUuid],
    );
  }

  Future<Map<String, dynamic>?> getOfflineEvaluationByUuid(
      String clientUuid) async {
    final database = await db;
    final result = await database.query(
      _tableSubmissions,
      where: 'client_uuid = ?',
      whereArgs: [clientUuid],
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first;
  }

  Future<int> deleteOfflineEvaluation(String clientUuid) async {
    final database = await db;
    return await database.delete(
      _tableSubmissions,
      where: 'client_uuid = ?',
      whereArgs: [clientUuid],
    );
  }

  Future<int> countPending() async {
    final database = await db;
    final result = await database.rawQuery(
      "SELECT COUNT(*) as c FROM $_tableSubmissions WHERE status IN ('saved_offline','synchronizing')",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> close() async {
    final database = _db;
    if (database != null && database.isOpen) {
      await database.close();
      _db = null;
    }
  }
}
