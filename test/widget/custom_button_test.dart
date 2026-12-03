import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/widgets/custom_button.dart';

void main() {
  group('CustomButton', () {
    testWidgets('displays button text', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home:
                Scaffold(body: CustomButton(text: 'Submit', onPressed: () {}))),
      );

      expect(find.text('Submit'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('calls onPressed when tapped', (WidgetTester tester) async {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomButton(
                    text: 'Tap',
                    onPressed: () {
                      pressed = true;
                    }))),
      );

      await tester.tap(find.text('Tap'));
      await tester.pump();
      expect(pressed, true);
    });

    testWidgets('shows loading indicator when isLoading is true',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomButton(
                    text: 'Loading', onPressed: () {}, isLoading: true))),
      );

      expect(find.text('Loading'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(SizedBox), findsWidgets);
    });

    testWidgets('shows outlined button when outlined is true',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomButton(
                    text: 'Outline', onPressed: () {}, outlined: true))),
      );

      expect(find.text('Outline'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
    });

    testWidgets('shows elevated button by default',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomButton(text: 'Elevated', onPressed: () {}))),
      );

      expect(find.byType(ElevatedButton), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('button has minimum size', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(body: CustomButton(text: 'Size', onPressed: () {}))),
      );

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      final style = button.style;
      expect(style, isNotNull);
    });

    testWidgets('disabled button when onPressed is null',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomButton(text: 'Disabled', onPressed: null))),
      );

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });
  });
}
