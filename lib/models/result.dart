class ResultCategory {
  final int? categoryId;
  final String? categoryName;
  final double averageScore;
  final double averagePercentage;
  final int numberOfResponses;

  ResultCategory({
    this.categoryId,
    this.categoryName,
    required this.averageScore,
    required this.averagePercentage,
    required this.numberOfResponses,
  });
}

class TeacherResult {
  final int teacherId;
  final String teacherName;
  final String? department;
  final List<PeriodResult> periods;

  TeacherResult({
    required this.teacherId,
    required this.teacherName,
    this.department,
    required this.periods,
  });
}

class PeriodResult {
  final int periodId;
  final String academicYear;
  final String semester;
  final double overallScore;
  final int totalWeight;
  final List<ResultCategory> categories;

  PeriodResult({
    required this.periodId,
    required this.academicYear,
    required this.semester,
    required this.overallScore,
    required this.totalWeight,
    required this.categories,
  });
}
