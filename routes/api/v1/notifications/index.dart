import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/notification_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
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

  final params = context.request.uri.queryParameters;
  final type = params['type'];
  final unreadOnly = params['unread'] == 'true';
  final page = int.tryParse(params['page'] ?? '1');
  final limit = int.tryParse(params['limit'] ?? '20');

  if ((type != null && !notificationTypes.contains(type)) ||
      page == null ||
      limit == null ||
      page < 1 ||
      limit < 1 ||
      limit > 50) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'type must be one of ${notificationTypes.join(', ')}, '
            'page 1 or more, limit between 1 and 50',
      },
    );
  }

  final all = await context
      .read<Db>()
      .collection('notifications')
      .find(visibleTo(userId).sortBy('createdAt', descending: true))
      .toList();

  // The badge number counts everything unread, whatever filter is used
  final unreadCount = all.where((n) => !isReadBy(n, userId)).length;

  final matching = all
      .where(
        (n) =>
            (type == null || n['type'] == type) &&
            (!unreadOnly || !isReadBy(n, userId)),
      )
      .toList();
  final pageItems = matching.skip((page - 1) * limit).take(limit);

  return Response.json(
    body: {
      'unreadCount': unreadCount,
      'total': matching.length,
      'page': page,
      'limit': limit,
      'totalPages': (matching.length / limit).ceil(),
      'data': pageItems.map((n) => notificationToJson(n, userId)).toList(),
    },
  );
}
