import 'package:tpe_mobile/models/auth_user.dart';

class Course {
  final int id;
  final String code;
  final String name;
  final int? departmentId;
  final String? departmentName;
  final int credits;

  Course({
    required this.id,
    required this.code,
    required this.name,
    this.departmentId,
    this.departmentName,
    this.credits = 3,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'] as int,
      code: json['code'] as String,
      name: json['name'] as String,
      departmentId: json['department_id'] as int?,
      departmentName: json['department'] as String?,
      credits: json['credits'] as int? ?? 3,
    );
  }
}

class TeacherCourseItem {
  final int courseId;
  final Course course;
  final List<AuthUser> teachers;

  TeacherCourseItem({
    required this.courseId,
    required this.course,
    required this.teachers,
  });
}
