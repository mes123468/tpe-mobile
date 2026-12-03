import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/screens/evaluation_offline_screen.dart';
import 'package:tpe_mobile/services/database_helper.dart';
import '../helpers/mock_secure_storage.dart';

class _FakeDatabaseHelper extends DatabaseHelper {
  @override
  Future<List<Map<String, dynamic>>> getPendingOfflineEvaluations() async => [];

  @override
  Future<List<Map<String, dynamic>>> getLocalDemoEvaluations() async => [
        {
          'course_code': 'DEMO-101',
          'course_name': 'Sample Course',
          'teacher_name': 'Sample Instructor',
          'status': 'local_demo',
          'items_json': '[{"criterion_id":9121,"score":4,"comment":"Helpful"}]',
        },
      ];
}

void main() {
  setUp(setupMockSecureStorage);

  testWidgets('local demo student can review saved answers on device',
      (tester) async {
    final auth = AuthProvider();
    await auth.enterLocalDemo();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => EvaluationProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: EvaluationOfflineScreen(database: _FakeDatabaseHelper()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DEMO-101 - Sample Course'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();

    expect(find.text('Rating: 4 / 5'), findsOneWidget);
    expect(find.text('Comment: Helpful'), findsOneWidget);
    expect(find.textContaining('sample data only'), findsOneWidget);
  });
}
