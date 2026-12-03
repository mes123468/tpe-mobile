class EvaluationSubmission {
  final int? id;
  final int? courseAssignmentId;
  final int? teacherId;
  final int? courseId;
  final int? evaluationPeriodId;
  final String? clientUuid;
  final String teacherName;
  final String courseCode;
  final String courseName;
  final String? college;
  final String? department;
  final String? semester;
  final String evaluationType;
  final String status;
  final String? submittedAt;

  EvaluationSubmission({
    this.id,
    this.courseAssignmentId,
    this.teacherId,
    this.courseId,
    this.evaluationPeriodId,
    this.clientUuid,
    required this.teacherName,
    required this.courseCode,
    required this.courseName,
    this.college,
    this.department,
    this.semester,
    required this.evaluationType,
    required this.status,
    this.submittedAt,
  });

  factory EvaluationSubmission.fromJson(Map<String, dynamic> json) {
    final teacher = json['teacher'] as Map?;
    final course = json['course'] as Map?;
    final departmentValue = json['department'];
    final courseDepartment = course?['department'] as Map?;
    final department =
        departmentValue is Map ? departmentValue : courseDepartment;
    final collegeValue = json['college'];
    final college =
        collegeValue is Map ? collegeValue : department?['college'] as Map?;
    return EvaluationSubmission(
      id: json['id'] as int?,
      courseAssignmentId: json['course_assignment_id'] as int? ??
          json['assignment_id'] as int? ??
          json['id'] as int?,
      teacherId: json['teacher_id'] as int? ?? teacher?['id'] as int?,
      courseId: json['course_id'] as int? ?? course?['id'] as int?,
      evaluationPeriodId: json['evaluation_period_id'] as int?,
      clientUuid: json['client_uuid'] as String?,
      teacherName: teacher?['name'] as String? ?? '',
      courseCode: course?['code'] as String? ?? '',
      courseName: course?['name'] as String? ?? '',
      college:
          collegeValue is String ? collegeValue : college?['name'] as String?,
      department: departmentValue is String
          ? departmentValue
          : department?['name'] as String?,
      semester: json['semester'] as String?,
      evaluationType: json['evaluation_type'] as String? ?? 'student',
      status: json['status'] as String? ?? 'saved_offline',
      submittedAt: json['submitted_at'] as String?,
    );
  }

  bool get isPending =>
      status == 'pending' ||
      status == 'saved_offline' ||
      status == 'synchronizing';
  bool get isCompleted => status == 'submitted';
  bool get isDuplicate => status == 'duplicate';
  bool get isRejected => status == 'rejected';
}

class EvaluationItem {
  final int criterionId;
  final int score;
  final String? comment;

  EvaluationItem({
    required this.criterionId,
    required this.score,
    this.comment,
  });

  Map<String, dynamic> toJson() {
    return {
      'criterion_id': criterionId,
      'score': score,
      'comment': comment,
    };
  }
}
