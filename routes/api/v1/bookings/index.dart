import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/booking_helper.dart';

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

  var selector = where.eq('userId', userId);
  final status = context.request.uri.queryParameters['status'];
  if (status != null) {
    if (!bookingStatuses.contains(status)) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'status must be one of: ${bookingStatuses.join(', ')}'},
      );
    }
    selector = selector.eq('status', status);
  }

  final bookings = context.read<Db>().collection('bookings');
  final results = await bookings.find(selector.sortBy('startsAt')).toList();

  return Response.json(
    body: {'data': results.map(bookingSummary).toList()},
  );
}
