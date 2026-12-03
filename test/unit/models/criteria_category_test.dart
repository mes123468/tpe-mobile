import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/criterion.dart';
import 'package:tpe_mobile/models/criteria_category.dart';

void main() {
  group('Criterion', () {
    test('fromJson creates criterion with all fields in English', () {
      final json = {
        'id': 1,
        'category_id': 1,
        'statement': 'The teacher explains concepts clearly',
        'statement_am': 'ጽሑፍ',
        'max_score': 5,
        'sort_order': 1,
        'is_required': true,
        'is_active': true,
      };

      final criterion = Criterion.fromJson(json, 'en');

      expect(criterion.id, 1);
      expect(criterion.categoryId, 1);
      expect(criterion.statement, 'The teacher explains concepts clearly');
      expect(criterion.statementAm, 'ጽሑፍ');
      expect(criterion.maxScore, 5);
      expect(criterion.sortOrder, 1);
      expect(criterion.isRequired, true);
      expect(criterion.isActive, true);
    });

    test('fromJson uses Amharic statement when locale is am', () {
      final json = {
        'id': 1,
        'category_id': 1,
        'statement': 'English statement',
        'statement_am': 'አማርኛ ጽሑፍ',
        'max_score': 5,
        'sort_order': 1,
        'is_required': true,
        'is_active': true,
      };

      final criterion = Criterion.fromJson(json, 'am');
      expect(criterion.statement, 'አማርኛ ጽሑፍ');
    });

    test('fromJson falls back to English when Amharic is null', () {
      final json = {
        'id': 1,
        'category_id': 1,
        'statement': 'English statement',
        'statement_am': null,
        'max_score': 5,
        'sort_order': 1,
        'is_required': true,
        'is_active': true,
      };

      final criterion = Criterion.fromJson(json, 'am');
      expect(criterion.statement, 'English statement');
    });

    test('fromJson defaults optional fields', () {
      final json = {
        'id': 1,
        'category_id': 1,
        'statement': 'Statement',
        'max_score': null,
        'sort_order': null,
        'is_required': null,
        'is_active': null,
      };

      final criterion = Criterion.fromJson(json, 'en');
      expect(criterion.maxScore, 5);
      expect(criterion.sortOrder, 0);
      expect(criterion.isRequired, true);
      expect(criterion.isActive, true);
    });
  });

  group('CriteriaCategory', () {
    test('fromJson creates category with criteria in English', () {
      final json = {
        'id': 1,
        'name': 'Teaching Quality',
        'name_am': 'የማስተማሪያ ጥራት',
        'weight': 30,
        'max_score': 5,
        'sort_order': 1,
        'criteria': [
          {
            'id': 1,
            'category_id': 1,
            'statement': 'Explains clearly',
            'statement_am': 'ግልጽ ያደርጋል',
            'max_score': 5,
            'sort_order': 1,
            'is_required': true,
            'is_active': true,
          },
        ],
      };

      final category = CriteriaCategory.fromJson(json, 'en');

      expect(category.id, 1);
      expect(category.name, 'Teaching Quality');
      expect(category.nameAm, 'የማስተማሪያ ጥራት');
      expect(category.weight, 30);
      expect(category.maxScore, 5);
      expect(category.sortOrder, 1);
      expect(category.criteria.length, 1);
      expect(category.criteria[0].statement, 'Explains clearly');
    });

    test('fromJson uses Amharic name when locale is am', () {
      final json = {
        'id': 1,
        'name': 'Teaching Quality',
        'name_am': 'የማስተማሪያ ጥራት',
        'weight': 30,
        'max_score': 5,
        'sort_order': 1,
        'criteria': [],
      };

      final category = CriteriaCategory.fromJson(json, 'am');
      expect(category.name, 'የማስተማሪያ ጥራት');
    });

    test('fromJson handles null criteria list', () {
      final json = {
        'id': 1,
        'name': 'Category',
        'weight': 10,
        'max_score': 5,
        'sort_order': 1,
        'criteria': null,
      };

      final category = CriteriaCategory.fromJson(json, 'en');
      expect(category.criteria, isEmpty);
    });

    test('fromJson defaults optional fields', () {
      final json = {
        'id': 1,
        'name': 'Category',
        'weight': null,
        'max_score': null,
        'sort_order': null,
        'criteria': [],
      };

      final category = CriteriaCategory.fromJson(json, 'en');
      expect(category.weight, 0);
      expect(category.maxScore, 5);
      expect(category.sortOrder, 0);
    });
  });
}
