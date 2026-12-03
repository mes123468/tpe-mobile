class EvaluationPeriod {
  final int id;
  final String academicYear;
  final String semester;
  final String startDate;
  final String endDate;
  final String status;
  final int minResponseThreshold;

  EvaluationPeriod({
    required this.id,
    required this.academicYear,
    required this.semester,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.minResponseThreshold,
  });

  factory EvaluationPeriod.fromJson(Map<String, dynamic> json) {
    return EvaluationPeriod(
      id: json['id'] as int,
      academicYear: json['academic_year'] as String,
      semester: json['semester'] as String,
      startDate: json['start_date'] as String,
      endDate: json['end_date'] as String,
      status: json['status'] as String? ?? 'open',
      minResponseThreshold: json['min_response_threshold'] as int? ?? 5,
    );
  }

  bool get isOpen => status == 'open';
  bool get isPublished => status == 'published';
  bool get isClosed => status == 'closed';
}
