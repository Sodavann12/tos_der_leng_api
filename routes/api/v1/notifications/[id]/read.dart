import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/notification_helper.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.put) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final db = context.read<Db>();
  final notifications = db.collection('notifications');

  if (id == 'all') {
    final unreadBefore = await countUnread(db, userId);
    await notifications.updateMany(
      visibleTo(userId).ne('readBy', userId),
      modify.addToSet('readBy', userId),
    );
    return Response.json(
      body: {
        'message': 'All notifications marked as read',
        'updated': unreadBefore,
        'unreadCount': await countUnread(db, userId),
      },
    );
  }

  final notificationId = int.tryParse(id);
  if (notificationId == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'id must be a notification ID or "all"'},
    );
  }

  // Only notifications this user can see, so other people's stay hidden
  final selector = where.eq('notificationId', notificationId).oneFrom(
    'userId',
    <dynamic>[userId, null],
  );
  final notification = await notifications.findOne(selector);
  if (notification == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Notification not found'},
    );
  }

  // addToSet means marking it twice changes nothing
  await notifications.updateOne(
    where.eq('notificationId', notificationId),
    modify.addToSet('readBy', userId),
  );

  return Response.json(
    body: {
      'message': 'Marked as read',
      'id': notificationId,
      'unreadCount': await countUnread(db, userId),
    },
  );
}
