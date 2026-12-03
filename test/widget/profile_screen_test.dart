import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/language_provider.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/screens/profile_screen.dart';
import '../helpers/mock_secure_storage.dart';

class _PasswordAuthProvider extends AuthProvider {
  String? currentPassword;
  String? newPassword;

  @override
  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    this.currentPassword = currentPassword;
    this.newPassword = newPassword;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setupMockSecureStorage();
  });

  testWidgets('profile change-password action calls the auth service',
      (tester) async {
    final auth = _PasswordAuthProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final changePasswordButton =
        find.widgetWithText(OutlinedButton, 'Change Password');
    await tester.ensureVisible(changePasswordButton);
    await tester.tap(changePasswordButton);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final fields =
        find.descendant(of: dialog, matching: find.byType(TextField));
    for (final (index, value) in [
      (0, 'old-password'),
      (1, 'new-password'),
      (2, 'new-password'),
    ]) {
      final field = fields.at(index);
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.enterText(field, value);
      await tester.pump();
    }
    final saveButton = find.descendant(
      of: dialog,
      matching: find.widgetWithText(ElevatedButton, 'Save'),
    );
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(auth.currentPassword, 'old-password');
    expect(auth.newPassword, 'new-password');
    expect(find.text('Password changed successfully.'), findsOneWidget);
  });
}
