class Criterion {
  final int id;
  final int categoryId;
  final String statement;
  final String? statementAm;
  final int maxScore;
  final int sortOrder;
  final bool isRequired;
  final bool isActive;

  Criterion({
    required this.id,
    required this.categoryId,
    required this.statement,
    this.statementAm,
    required this.maxScore,
    required this.sortOrder,
    required this.isRequired,
    required this.isActive,
  });

  factory Criterion.fromJson(Map<String, dynamic> json, String locale) {
    return Criterion(
      id: json['id'] as int,
      categoryId: json['category_id'] as int,
      statement: locale == 'am' && json['statement_am'] != null
          ? json['statement_am'] as String
          : json['statement'] as String,
      statementAm: json['statement_am'] as String?,
      maxScore: json['max_score'] as int? ?? 5,
      sortOrder: json['sort_order'] as int? ?? 0,
      isRequired: json['is_required'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
