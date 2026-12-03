import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/course.dart';
import 'package:tpe_mobile/models/auth_user.dart';

void main() {
  group('Course', () {
    test('fromJson creates course with all fields', () {
      final json = {
        'id': 1,
        'code': 'CS101',
        'name': 'Introduction to Computer Science',
        'department_id': 5,
        'department': 'Computer Science',
        'credits': 4,
      };

      final course = Course.fromJson(json);

      expect(course.id, 1);
      expect(course.code, 'CS101');
      expect(course.name, 'Introduction to Computer Science');
      expect(course.departmentId, 5);
      expect(course.departmentName, 'Computer Science');
      expect(course.credits, 4);
    });

    test('fromJson defaults credits to 3 when null', () {
      final json = {
        'id': 2,
        'code': 'MATH101',
        'name': 'Calculus',
        'credits': null,
      };

      final course = Course.fromJson(json);
      expect(course.credits, 3);
    });

    test('fromJson handles null optional fields', () {
      final json = {
        'id': 3,
        'code': 'GEN101',
        'name': 'General Studies',
        'department_id': null,
        'department': null,
      };

      final course = Course.fromJson(json);
      expect(course.departmentId, isNull);
      expect(course.departmentName, isNull);
      expect(course.credits, 3);
    });
  });

  group('TeacherCourseItem', () {
    test('creates item with course and teachers', () {
      final course = Course(id: 1, code: 'CS101', name: 'Intro to CS');
      final teachers = [
        AuthUser(
            id: 1,
            name: 'Dr. Smith',
            email: 'smith@uni.edu',
            role: 'teacher',
            token: 't'),
        AuthUser(
            id: 2,
            name: 'Dr. Jones',
            email: 'jones@uni.edu',
            role: 'teacher',
            token: 't'),
      ];

      final item = TeacherCourseItem(
        courseId: 1,
        course: course,
        teachers: teachers,
      );

      expect(item.courseId, 1);
      expect(item.course, course);
      expect(item.teachers.length, 2);
      expect(item.teachers[0].name, 'Dr. Smith');
    });
  });
}
