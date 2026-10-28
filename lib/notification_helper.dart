import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/db_helper.dart';

const notificationTypes = ['booking', 'payment', 'deal', 'tip'];

/// Notifications a user can see: their own plus broadcasts (userId is null).
SelectorBuilder visibleTo(String userId) =>
    where.oneFrom('userId', <dynamic>[userId, null]);

/// Read state is stored per user, so one person marking a broadcast as
/// read does not change it for anyone else.
bool isReadBy(Map<String, dynamic> n, String userId) =>
    (n['readBy'] as List? ?? <dynamic>[]).contains(userId);

Future<int> countUnread(Db db, String userId) async {
  final unread = await db
      .collection('notifications')
      .find(visibleTo(userId).ne('readBy', userId))
      .toList();
  return unread.length;
}

/// Creates a personal notification. It never throws, because a failed
/// notification must not break a payment or a cancellation.
Future<void> createNotification(
  Db db, {
  required String userId,
  required String type,
  required String title,
  required String message,
}) async {
  try {
    final notifications = db.collection('notifications');
    await notifications.insertOne({
      'notificationId': await nextId(notifications, 'notificationId'),
      'userId': userId,
      'type': type,
      'title': title,
      'message': message,
      'readBy': <String>[],
      'createdAt': DateTime.now().toUtc(),
    });
  } catch (e) {
    // ignore: avoid_print
    print('Could not create notification: $e');
  }
}

Map<String, dynamic> notificationToJson(
  Map<String, dynamic> n,
  String userId,
) {
  return {
    'id': n['notificationId'],
    'type': n['type'],
    'title': n['title'],
    'message': n['message'],
    'read': isReadBy(n, userId),
    'createdAt': (n['createdAt'] as DateTime).toIso8601String(),
  };
}
