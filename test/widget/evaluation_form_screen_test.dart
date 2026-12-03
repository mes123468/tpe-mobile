import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/screens/evaluation_form_screen.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/database_helper.dart';
import '../helpers/mock_secure_storage.dart';

class _FakeApiService extends ApiService {
  int? submittedTeacherId;
  int? submittedCourseId;
  int? submittedPeriodId;
  int? submittedCourseAssignmentId;

  _FakeApiService() : super(dio: Dio());

  @override
  Future<Map<String, dynamic>> getEvaluationForm({String? semester}) async => {
        'data': {
          'period': {
            'id': 4,
            'academic_year': '2025/2026',
            'semester': 'Second',
            'start_date': '2026-01-01',
            'end_date': '2026-06-30',
          },
          'categories': [
            {
              'id': 2,
              'name': 'Teaching',
              'weight': 100,
              'criteria': [
                {
                  'id': 15,
                  'category_id': 2,
                  'statement': 'Explains course material clearly',
                },
              ],
            },
          ],
          'teacher_courses': [],
        },
      };

  @override
  Future<List<EvaluationSubmission>> getPendingEvaluations() async => [];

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
  }) async {
    submittedTeacherId = teacherId;
    submittedCourseId = courseId;
    submittedPeriodId = evaluationPeriodId;
    submittedCourseAssignmentId = courseAssignmentId;
    return {'success': true};
  }
}

class _FakeDatabaseHelper extends DatabaseHelper {
  @override
  Future<int> countPending() async => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setupMockSecureStorage();
  });

  testWidgets('submits the selected teacher and course IDs', (tester) async {
    final api = _FakeApiService();
    final submission = EvaluationSubmission(
      teacherId: 31,
      courseId: 42,
      courseAssignmentId: 52,
      evaluationPeriodId: 4,
      teacherName: 'Teacher',
      courseCode: 'CS101',
      courseName: 'Computer Science',
      evaluationType: 'student',
      status: 'pending',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(
            create: (_) => EvaluationProvider(
              api: api,
              database: _FakeDatabaseHelper(),
            ),
          ),
        ],
        child: MaterialApp(
          initialRoute: '/form',
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: RouteSettings(
              name: settings.name,
              arguments: submission,
            ),
            builder: (_) => const EvaluationFormScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Explains course material clearly'), findsOneWidget);
    await tester.tap(find.byType(ChoiceChip).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Submit').first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(ElevatedButton, 'Submit'),
    ));
    await tester.pumpAndSettle();

    expect(api.submittedTeacherId, 31);
    expect(api.submittedCourseId, 42);
    expect(api.submittedPeriodId, 4);
    expect(api.submittedCourseAssignmentId, 52);
  });

  test('evaluation form route preserves the selected target', () {
    final submission = EvaluationSubmission(
      teacherId: 31,
      courseId: 42,
      evaluationPeriodId: 4,
      teacherName: 'Teacher',
      courseCode: 'CS101',
      courseName: 'Computer Science',
      evaluationType: 'student',
      status: 'pending',
    );

    final route = AppRoutes.onGenerateRoute(
      RouteSettings(
        name: AppRoutes.evaluationForm,
        arguments: submission,
      ),
    );

    expect(route?.settings.arguments, same(submission));
  });
}
