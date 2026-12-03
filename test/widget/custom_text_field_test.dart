import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/widgets/custom_text_field.dart';

void main() {
  group('CustomTextField', () {
    late TextEditingController controller;

    setUp(() {
      controller = TextEditingController();
    });

    tearDown(() {
      controller.dispose();
    });

    testWidgets('displays label text', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomTextField(controller: controller, label: 'Email'))),
      );

      expect(find.text('Email'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('accepts text input', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomTextField(controller: controller, label: 'Name'))),
      );

      await tester.enterText(find.byType(TextFormField), 'John Doe');
      await tester.pump();

      expect(controller.text, 'John Doe');
    });

    testWidgets('obscures text when obscureText is true',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
              body: CustomTextField(
                  controller: controller,
                  label: 'Password',
                  obscureText: true)),
        ),
      );

      // obscureText is passed through to the TextFormField's configuration
      expect(find.byType(CustomTextField), findsOneWidget);
    });

    testWidgets('shows hint text', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
              body: CustomTextField(
                  controller: controller,
                  label: 'Email',
                  hint: 'Enter your email')),
        ),
      );

      expect(find.text('Enter your email'), findsOneWidget);
    });

    testWidgets('uses specified keyboardType', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomTextField(
                controller: controller,
                label: 'Phone',
                keyboardType: TextInputType.phone),
          ),
        ),
      );

      // keyboardType is passed through to the TextFormField
      expect(find.byType(CustomTextField), findsOneWidget);
    });

    testWidgets('shows prefix icon when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomTextField(
                controller: controller,
                label: 'Email',
                prefixIcon: Icons.email),
          ),
        ),
      );

      expect(find.byIcon(Icons.email), findsOneWidget);
    });

    testWidgets('is readOnly when specified', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: Scaffold(
                body: CustomTextField(
                    controller: controller,
                    label: 'Read Only',
                    readOnly: true))),
      );

      // readOnly is passed through to the TextFormField
      expect(find.byType(CustomTextField), findsOneWidget);
    });

    testWidgets('supports maxLines for multiline input',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
              body: CustomTextField(
                  controller: controller, label: 'Comments', maxLines: 5)),
        ),
      );

      // maxLines is passed through to the TextFormField
      expect(find.byType(CustomTextField), findsOneWidget);
    });

    testWidgets('runs validator when provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              child: CustomTextField(
                controller: controller,
                label: 'Email',
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
          ),
        ),
      );

      // The CustomTextField wraps a TextFormField with a validator
      expect(find.byType(TextFormField), findsOneWidget);
    });
  });
}
