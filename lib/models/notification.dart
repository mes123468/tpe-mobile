class AppNotification {
  final int id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final String? createdAt;
  final Map<String, dynamic>? data;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    this.createdAt,
    this.data,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      type: type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      data: data,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json, String locale) {
    return AppNotification(
      id: json['id'] as int,
      title: locale == 'am' && json['title_am'] != null
          ? json['title_am'] as String
          : json['title'] as String,
      body: locale == 'am' && json['body_am'] != null
          ? json['body_am'] as String
          : json['body'] as String,
      type: json['type'] as String? ?? 'info',
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at'] as String?,
      data: json['data'] as Map<String, dynamic>?,
    );
  }
}
