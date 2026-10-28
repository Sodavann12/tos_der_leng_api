import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/booking_helper.dart';

Future<Response> onRequest(RequestContext context, String bookingId) async {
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

  final id = int.tryParse(bookingId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid booking ID'},
    );
  }

  final bookings = context.read<Db>().collection('bookings');
  final booking = await findOwnBooking(bookings, id, userId);
  if (booking == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Booking not found'},
    );
  }

  if (booking['status'] != 'Upcoming') {
    return Response.json(
      statusCode: 409,
      body: {'error': 'Tickets are only available for upcoming bookings'},
    );
  }

  return Response.json(
    body: {
      'ticketCode': booking['ticketCode'],
      // The app draws the QR image from this text
      'qrPayload': booking['ticketCode'],
      'type': booking['type'],
      'title': booking['title'],
      'startsAt': (booking['startsAt'] as DateTime).toIso8601String(),
      'passenger': booking['passenger'],
      'details': booking['details'],
      'checkedIn': booking['checkedIn'] ?? false,
    },
  );
}
