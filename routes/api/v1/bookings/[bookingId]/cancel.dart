import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/booking_helper.dart';
import 'package:tos_der_leng_api/fulfillment_helper.dart';
import 'package:tos_der_leng_api/notification_helper.dart';

Future<Response> onRequest(RequestContext context, String bookingId) async {
  if (context.request.method != HttpMethod.post) {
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

  final db = context.read<Db>();
  final bookings = db.collection('bookings');
  final booking = await findOwnBooking(bookings, id, userId);
  if (booking == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Booking not found'},
    );
  }

  final status = booking['status'] as String;
  if (status != 'Upcoming') {
    return Response.json(
      statusCode: 409,
      body: {'error': 'Only upcoming bookings can be cancelled ($status)'},
    );
  }
  if (booking['checkedIn'] == true) {
    return Response.json(
      statusCode: 409,
      body: {'error': 'This ticket has already been used'},
    );
  }

  final now = DateTime.now().toUtc();
  final startsAt = booking['startsAt'] as DateTime;
  if (!startsAt.isAfter(now)) {
    return Response.json(
      statusCode: 409,
      body: {'error': 'This booking has already started'},
    );
  }

  final percent = refundPercent(startsAt, now);
  final total = booking['totalUsd'] as num;
  final amount = double.parse((total * percent / 100).toStringAsFixed(2));

  final refund = <String, dynamic>{
    'percent': percent,
    'amountUsd': amount,
    'requestedAt': now,
  };

  await bookings.updateOne(
    where.eq('bookingId', id).eq('userId', userId),
    modify
        .set('status', 'Cancelled')
        .set('refund', refund)
        .set('cancelledAt', now),
  );

  // Give the seat, room dates or experience spots back
  await restoreInventory(db, booking);

  final refundText = amount > 0
      ? 'A refund of \$${amount.toStringAsFixed(2)} ($percent%) is being '
            'processed.'
      : 'No refund is due.';
  await createNotification(
    db,
    userId: userId,
    type: 'booking',
    title: 'Booking cancelled',
    message: '"${booking['title']}" was cancelled. $refundText',
  );

  return Response.json(
    body: {'message': 'Booking cancelled', 'refund': refundToJson(refund)},
  );
}
