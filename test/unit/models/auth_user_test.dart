import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/auth_user.dart';

void main() {
  group('AuthUser', () {
    test('fromJson creates user with all fields', () {
      final json = {
        'id': 1,
        'name': 'John Doe',
        'email': 'john@example.com',
        'phone': '+1234567890',
        'role': 'student',
        'department_id': 5,
        'department': 'Computer Science',
        'department_code': 'CS',
        'employee_or_student_id': 'STU001',
        'is_active': true,
        'client_uuid': 'uuid-123',
      };

      final user = AuthUser.fromJson(json, 'test-token');

      expect(user.id, 1);
      expect(user.name, 'John Doe');
      expect(user.email, 'john@example.com');
      expect(user.phone, '+1234567890');
      expect(user.role, 'student');
      expect(user.departmentId, 5);
      expect(user.department, 'Computer Science');
      expect(user.departmentCode, 'CS');
      expect(user.employeeOrStudentId, 'STU001');
      expect(user.isActive, true);
      expect(user.clientUuid, 'uuid-123');
      expect(user.token, 'test-token');
    });

    test('fromJson handles null optional fields', () {
      final json = {
        'id': 2,
        'name': 'Jane Doe',
        'email': 'jane@example.com',
        'role': 'teacher',
      };

      final user = AuthUser.fromJson(json, 'token-2');

      expect(user.phone, isNull);
      expect(user.departmentId, isNull);
      expect(user.department, isNull);
      expect(user.departmentCode, isNull);
      expect(user.employeeOrStudentId, isNull);
      expect(user.isActive, true);
      expect(user.clientUuid, isNull);
    });

    test('fromJson defaults role to student when null', () {
      final json = {
        'id': 3,
        'name': 'Test User',
        'email': 'test@example.com',
        'role': null,
      };

      final user = AuthUser.fromJson(json, 'token-3');
      expect(user.role, 'student');
    });

    test('fromJson defaults isActive to true when null', () {
      final json = {
        'id': 4,
        'name': 'Test User',
        'email': 'test@example.com',
        'role': 'student',
        'is_active': null,
      };

      final user = AuthUser.fromJson(json, 'token-4');
      expect(user.isActive, true);
    });

    test('toJson returns correct map', () {
      final user = AuthUser(
        id: 1,
        name: 'John Doe',
        email: 'john@example.com',
        phone: '+1234567890',
        role: 'student',
        departmentId: 5,
        department: 'Computer Science',
        departmentCode: 'CS',
        employeeOrStudentId: 'STU001',
        isActive: true,
        clientUuid: 'uuid-123',
        token: 'test-token',
      );

      final json = user.toJson();

      expect(json['id'], 1);
      expect(json['name'], 'John Doe');
      expect(json['email'], 'john@example.com');
      expect(json['phone'], '+1234567890');
      expect(json['role'], 'student');
      expect(json['department_id'], 5);
      expect(json['department'], 'Computer Science');
      expect(json['department_code'], 'CS');
      expect(json['employee_or_student_id'], 'STU001');
      expect(json['is_active'], true);
      expect(json['client_uuid'], 'uuid-123');
    });

    test('role getters return correct values for student', () {
      final user = AuthUser(
          id: 1,
          name: 'Student',
          email: 's@e.com',
          role: 'student',
          token: 't');
      expect(user.isStudent, true);
      expect(user.isTeacher, false);
      expect(user.isDepartmentHead, false);
      expect(user.isDean, false);
      expect(user.isAdministrator, false);
    });

    test('role getters return correct values for teacher', () {
      final user = AuthUser(
          id: 1,
          name: 'Teacher',
          email: 't@e.com',
          role: 'teacher',
          token: 't');
      expect(user.isStudent, false);
      expect(user.isTeacher, true);
      expect(user.isDepartmentHead, false);
      expect(user.isDean, false);
      expect(user.isAdministrator, false);
    });

    test('role getters return correct values for department_head', () {
      final user = AuthUser(
          id: 1,
          name: 'Head',
          email: 'h@e.com',
          role: 'department_head',
          token: 't');
      expect(user.isDepartmentHead, true);
    });

    test('role getters return correct values for dean', () {
      final user = AuthUser(
          id: 1, name: 'Dean', email: 'd@e.com', role: 'dean', token: 't');
      expect(user.isDean, true);
    });

    test('role getters return correct values for administrator', () {
      final user = AuthUser(
          id: 1,
          name: 'Admin',
          email: 'a@e.com',
          role: 'administrator',
          token: 't');
      expect(user.isAdministrator, true);
    });
  });
}
