import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';

void main() {
  group('EvaluationSubmission', () {
    test('fromJson creates submission with nested teacher and course', () {
      final json = {
        'id': 1,
        'client_uuid': 'uuid-123',
        'teacher': {'name': 'Dr. Smith'},
        'course': {'code': 'CS101', 'name': 'Intro to CS'},
        'department': 'Computer Science',
        'semester': 'First',
        'evaluation_type': 'student',
        'status': 'submitted',
        'submitted_at': '2024-10-15 10:30:00',
      };

      final submission = EvaluationSubmission.fromJson(json);

      expect(submission.id, 1);
      expect(submission.clientUuid, 'uuid-123');
      expect(submission.teacherName, 'Dr. Smith');
      expect(submission.courseCode, 'CS101');
      expect(submission.courseName, 'Intro to CS');
      expect(submission.department, 'Computer Science');
      expect(submission.semester, 'First');
      expect(submission.evaluationType, 'student');
      expect(submission.status, 'submitted');
      expect(submission.submittedAt, '2024-10-15 10:30:00');
    });

    test('fromJson handles null nested objects', () {
      final json = {
        'id': null,
        'client_uuid': null,
        'teacher': null,
        'course': null,
        'evaluation_type': null,
        'status': null,
      };

      final submission = EvaluationSubmission.fromJson(json);

      expect(submission.id, isNull);
      expect(submission.clientUuid, isNull);
      expect(submission.teacherName, '');
      expect(submission.courseCode, '');
      expect(submission.courseName, '');
      expect(submission.evaluationType, 'student');
      expect(submission.status, 'saved_offline');
    });

    test('isPending returns true for saved_offline status', () {
      final submission = EvaluationSubmission(
        teacherName: 'Dr. Smith',
        courseCode: 'CS101',
        courseName: 'Intro to CS',
        evaluationType: 'student',
        status: 'saved_offline',
      );
      expect(submission.isPending, true);
    });

    test('isPending returns true for synchronizing status', () {
      final submission = EvaluationSubmission(
        teacherName: 'Dr. Smith',
        courseCode: 'CS101',
        courseName: 'Intro to CS',
        evaluationType: 'student',
        status: 'synchronizing',
      );
      expect(submission.isPending, true);
    });

    test('isCompleted returns true for submitted status', () {
      final submission = EvaluationSubmission(
        teacherName: 'Dr. Smith',
        courseCode: 'CS101',
        courseName: 'Intro to CS',
        evaluationType: 'student',
        status: 'submitted',
      );
      expect(submission.isCompleted, true);
    });

    test('isDuplicate returns true for duplicate status', () {
      final submission = EvaluationSubmission(
        teacherName: 'Dr. Smith',
        courseCode: 'CS101',
        courseName: 'Intro to CS',
        evaluationType: 'student',
        status: 'duplicate',
      );
      expect(submission.isDuplicate, true);
    });

    test('isRejected returns true for rejected status', () {
      final submission = EvaluationSubmission(
        teacherName: 'Dr. Smith',
        courseCode: 'CS101',
        courseName: 'Intro to CS',
        evaluationType: 'student',
        status: 'rejected',
      );
      expect(submission.isRejected, true);
    });
  });

  group('EvaluationItem', () {
    test('toJson returns correct map', () {
      final item = EvaluationItem(
        criterionId: 1,
        score: 4,
        comment: 'Good performance',
      );

      final json = item.toJson();

      expect(json['criterion_id'], 1);
      expect(json['score'], 4);
      expect(json['comment'], 'Good performance');
    });

    test('toJson handles null comment', () {
      final item = EvaluationItem(
        criterionId: 2,
        score: 5,
      );

      final json = item.toJson();

      expect(json['criterion_id'], 2);
      expect(json['score'], 5);
      expect(json['comment'], isNull);
    });
  });
}
