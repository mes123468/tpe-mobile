class AuthUser {
  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final int? departmentId;
  final String? department;
  final String? departmentCode;
  final String? employeeOrStudentId;
  final bool isActive;
  final bool isLocalDemo;
  final String? clientUuid;
  final String token;

  AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.role,
    this.departmentId,
    this.department,
    this.departmentCode,
    this.employeeOrStudentId,
    this.isActive = true,
    this.isLocalDemo = false,
    this.clientUuid,
    required this.token,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json, String token) {
    return AuthUser(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      role: json['role'] as String? ?? 'student',
      departmentId: json['department_id'] as int?,
      department: json['department'] as String?,
      departmentCode: json['department_code'] as String?,
      employeeOrStudentId: json['employee_or_student_id'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      isLocalDemo: json['is_local_demo'] as bool? ?? false,
      clientUuid: json['client_uuid'] as String?,
      token: token,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role,
      'department_id': departmentId,
      'department': department,
      'department_code': departmentCode,
      'employee_or_student_id': employeeOrStudentId,
      'is_active': isActive,
      'is_local_demo': isLocalDemo,
      'client_uuid': clientUuid,
    };
  }

  bool get isStudent => role == 'student';
  bool get isTeacher => role == 'teacher' || role == 'instructor';
  bool get isDepartmentHead => role == 'department_head';
  bool get isDean => role == 'dean';
  bool get isAdministrator => role == 'administrator' || role == 'admin';
}
