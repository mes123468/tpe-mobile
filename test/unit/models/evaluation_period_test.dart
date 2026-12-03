import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/evaluation_period.dart';

void main() {
  group('EvaluationPeriod', () {
    test('fromJson creates period with all fields', () {
      final json = {
        'id': 1,
        'academic_year': '2024/2025',
        'semester': 'First',
        'start_date': '2024-09-01',
        'end_date': '2024-12-31',
        'status': 'open',
        'min_response_threshold': 5,
      };

      final period = EvaluationPeriod.fromJson(json);

      expect(period.id, 1);
      expect(period.academicYear, '2024/2025');
      expect(period.semester, 'First');
      expect(period.startDate, '2024-09-01');
      expect(period.endDate, '2024-12-31');
      expect(period.status, 'open');
      expect(period.minResponseThreshold, 5);
    });

    test('fromJson defaults minResponseThreshold to 5 when null', () {
      final json = {
        'id': 2,
        'academic_year': '2023/2024',
        'semester': 'Second',
        'start_date': '2024-01-01',
        'end_date': '2024-05-31',
        'status': 'closed',
        'min_response_threshold': null,
      };

      final period = EvaluationPeriod.fromJson(json);
      expect(period.minResponseThreshold, 5);
    });

    test(
        'fromJson treats a period from the active form as open when status is omitted',
        () {
      final period = EvaluationPeriod.fromJson({
        'id': 3,
        'academic_year': '2025/2026',
        'semester': 'Second',
        'start_date': '2026-01-01',
        'end_date': '2026-06-30',
      });

      expect(period.isOpen, isTrue);
    });

    test('isOpen returns true when status is open', () {
      final period = EvaluationPeriod(
        id: 1,
        academicYear: '2024/2025',
        semester: 'First',
        startDate: '2024-09-01',
        endDate: '2024-12-31',
        status: 'open',
        minResponseThreshold: 5,
      );
      expect(period.isOpen, true);
      expect(period.isPublished, false);
      expect(period.isClosed, false);
    });

    test('isPublished returns true when status is published', () {
      final period = EvaluationPeriod(
        id: 1,
        academicYear: '2024/2025',
        semester: 'First',
        startDate: '2024-09-01',
        endDate: '2024-12-31',
        status: 'published',
        minResponseThreshold: 5,
      );
      expect(period.isPublished, true);
      expect(period.isOpen, false);
      expect(period.isClosed, false);
    });

    test('isClosed returns true when status is closed', () {
      final period = EvaluationPeriod(
        id: 1,
        academicYear: '2024/2025',
        semester: 'First',
        startDate: '2024-09-01',
        endDate: '2024-12-31',
        status: 'closed',
        minResponseThreshold: 5,
      );
      expect(period.isClosed, true);
      expect(period.isOpen, false);
      expect(period.isPublished, false);
    });
  });
}
