import 'package:flutter_test/flutter_test.dart';
import 'package:tpe_mobile/models/notification.dart';

void main() {
  group('AppNotification', () {
    test('fromJson creates notification with all fields in English', () {
      final json = {
        'id': 1,
        'title': 'Evaluation Open',
        'body': 'The evaluation period is now open.',
        'title_am': 'ጽሑፍ',
        'body_am': 'አካላዊ',
        'type': 'evaluation',
        'is_read': false,
        'created_at': '2024-10-01 08:00:00',
        'data': {'period_id': 1},
      };

      final notification = AppNotification.fromJson(json, 'en');

      expect(notification.id, 1);
      expect(notification.title, 'Evaluation Open');
      expect(notification.body, 'The evaluation period is now open.');
      expect(notification.type, 'evaluation');
      expect(notification.isRead, false);
      expect(notification.createdAt, '2024-10-01 08:00:00');
      expect(notification.data, {'period_id': 1});
    });

    test('fromJson uses Amharic text when locale is am', () {
      final json = {
        'id': 1,
        'title': 'English Title',
        'body': 'English Body',
        'title_am': 'አማርኛ ርዕስ',
        'body_am': 'አማርኛ አካል',
        'type': 'info',
        'is_read': false,
      };

      final notification = AppNotification.fromJson(json, 'am');
      expect(notification.title, 'አማርኛ ርዕስ');
      expect(notification.body, 'አማርኛ አካል');
    });

    test('fromJson falls back to English when Amharic is null', () {
      final json = {
        'id': 1,
        'title': 'English Title',
        'body': 'English Body',
        'title_am': null,
        'body_am': null,
        'type': 'info',
        'is_read': false,
      };

      final notification = AppNotification.fromJson(json, 'am');
      expect(notification.title, 'English Title');
      expect(notification.body, 'English Body');
    });

    test('fromJson defaults type to info when null', () {
      final json = {
        'id': 1,
        'title': 'Title',
        'body': 'Body',
        'type': null,
        'is_read': null,
      };

      final notification = AppNotification.fromJson(json, 'en');
      expect(notification.type, 'info');
      expect(notification.isRead, false);
    });

    test('fromJson handles null data and createdAt', () {
      final json = {
        'id': 1,
        'title': 'Title',
        'body': 'Body',
        'type': 'info',
        'is_read': false,
        'created_at': null,
        'data': null,
      };

      final notification = AppNotification.fromJson(json, 'en');
      expect(notification.createdAt, isNull);
      expect(notification.data, isNull);
    });
  });
}
