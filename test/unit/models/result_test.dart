import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/result.dart';

void main() {
  group('ResultCategory', () {
    test('creates with all fields', () {
      final category = ResultCategory(
        categoryId: 1,
        categoryName: 'Teaching Quality',
        averageScore: 4.2,
        averagePercentage: 84.0,
        numberOfResponses: 25,
      );

      expect(category.categoryId, 1);
      expect(category.categoryName, 'Teaching Quality');
      expect(category.averageScore, 4.2);
      expect(category.averagePercentage, 84.0);
      expect(category.numberOfResponses, 25);
    });

    test('creates with null optional fields', () {
      final category = ResultCategory(
        averageScore: 3.5,
        averagePercentage: 70.0,
        numberOfResponses: 10,
      );

      expect(category.categoryId, isNull);
      expect(category.categoryName, isNull);
      expect(category.averageScore, 3.5);
    });
  });

  group('TeacherResult', () {
    test('creates with all fields', () {
      final periods = [
        PeriodResult(
          periodId: 1,
          academicYear: '2024/2025',
          semester: 'First',
          overallScore: 4.0,
          totalWeight: 100,
          categories: [],
        ),
      ];

      final result = TeacherResult(
        teacherId: 1,
        teacherName: 'Dr. Smith',
        department: 'Computer Science',
        periods: periods,
      );

      expect(result.teacherId, 1);
      expect(result.teacherName, 'Dr. Smith');
      expect(result.department, 'Computer Science');
      expect(result.periods.length, 1);
    });

    test('creates with null department', () {
      final result = TeacherResult(
        teacherId: 2,
        teacherName: 'Dr. Jones',
        periods: [],
      );

      expect(result.department, isNull);
      expect(result.periods, isEmpty);
    });
  });

  group('PeriodResult', () {
    test('creates with all fields and categories', () {
      final categories = [
        ResultCategory(
          categoryId: 1,
          categoryName: 'Teaching',
          averageScore: 4.0,
          averagePercentage: 80.0,
          numberOfResponses: 20,
        ),
        ResultCategory(
          categoryId: 2,
          categoryName: 'Research',
          averageScore: 3.5,
          averagePercentage: 70.0,
          numberOfResponses: 15,
        ),
      ];

      final result = PeriodResult(
        periodId: 1,
        academicYear: '2024/2025',
        semester: 'First',
        overallScore: 3.8,
        totalWeight: 100,
        categories: categories,
      );

      expect(result.periodId, 1);
      expect(result.academicYear, '2024/2025');
      expect(result.semester, 'First');
      expect(result.overallScore, 3.8);
      expect(result.totalWeight, 100);
      expect(result.categories.length, 2);
      expect(result.categories[0].categoryName, 'Teaching');
      expect(result.categories[1].categoryName, 'Research');
    });

    test('creates with empty categories', () {
      final result = PeriodResult(
        periodId: 2,
        academicYear: '2023/2024',
        semester: 'Second',
        overallScore: 0.0,
        totalWeight: 0,
        categories: [],
      );

      expect(result.categories, isEmpty);
      expect(result.overallScore, 0.0);
    });
  });
}
