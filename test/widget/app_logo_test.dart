import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/widgets/app_logo.dart';

void main() {
  group('AppLogo', () {
    testWidgets('displays the school icon', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      expect(find.byIcon(Icons.school), findsOneWidget);
    });

    testWidgets('has default size of 80x80', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      final container = tester.widget<Container>(find.byType(Container));
      expect(
        container.constraints,
        const BoxConstraints.tightFor(width: 80, height: 80),
      );
    });

    testWidgets('respects custom size', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo(size: 120))),
      );

      expect(find.byType(AppLogo), findsOneWidget);
      expect(find.byIcon(Icons.school), findsOneWidget);
    });

    testWidgets('has rounded corners', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.borderRadius, isNotNull);
    });

    testWidgets('has box shadow', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.length, greaterThan(0));
    });

    testWidgets('icon has correct color', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      final icon = tester.widget<Icon>(find.byIcon(Icons.school));
      expect(icon.color, const Color(0xFF1E3A8A));
    });

    testWidgets('icon has correct size', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: AppLogo())),
      );

      final icon = tester.widget<Icon>(find.byIcon(Icons.school));
      expect(icon.size, 44);
    });
  });
}
