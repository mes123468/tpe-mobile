import 'package:tpe_mobile/models/criterion.dart';

class CriteriaCategory {
  final int id;
  final String name;
  final String? nameAm;
  final int weight;
  final int maxScore;
  final int sortOrder;
  final List<Criterion> criteria;

  CriteriaCategory({
    required this.id,
    required this.name,
    this.nameAm,
    required this.weight,
    required this.maxScore,
    required this.sortOrder,
    required this.criteria,
  });

  factory CriteriaCategory.fromJson(Map<String, dynamic> json, String locale) {
    final criteriaList = (json['criteria'] as List? ?? [])
        .map((c) => Criterion.fromJson(c, locale))
        .toList();

    return CriteriaCategory(
      id: json['id'] as int,
      name: locale == 'am' && json['name_am'] != null
          ? json['name_am'] as String
          : json['name'] as String,
      nameAm: json['name_am'] as String?,
      weight: json['weight'] as int? ?? 0,
      maxScore: json['max_score'] as int? ?? 5,
      sortOrder: json['sort_order'] as int? ?? 0,
      criteria: criteriaList,
    );
  }
}
