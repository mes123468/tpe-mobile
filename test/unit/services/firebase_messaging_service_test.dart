import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/services/firebase_messaging_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Firebase initialization failure does not escape to app startup',
      () async {
    await expectLater(FirebaseMessagingService.initialize(), completes);
  });
}
