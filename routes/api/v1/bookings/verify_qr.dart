import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final payload = getAuthPayload(context);
  if (payload == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final db = context.read<Db>();

  // Only staff accounts can scan tickets
  final staff = await db
      .collection('users')
      .findOne(where.eq('email', payload['email']));
  if (staff == null || staff['role'] != 'staff') {
    return Response.json(
      statusCode: 403,
      body: {'error': 'Staff access only'},
    );
  }

  final String ticketCode;
  try {
    final body =
        jsonDecode(await context.request.body()) as Map<String, dynamic>;
    ticketCode = body['ticketCode'] as String;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Body must be like {"ticketCode": "TDL-XXXX-XXXX"}'},
    );
  }

  final code = ticketCode.trim().toUpperCase();
  final bookings = db.collection('bookings');
  final booking = await bookings.findOne(where.eq('ticketCode', code));

  if (booking == null) {
    return Response.json(
      statusCode: 404,
      body: {'valid': false, 'reason': 'Ticket not found'},
    );
  }
  if (booking['status'] == 'Cancelled') {
    return Response.json(
      statusCode: 409,
      body: {'valid': false, 'reason': 'This booking was cancelled'},
    );
  }
  if (booking['status'] == 'Completed') {
    return Response.json(
      statusCode: 409,
      body: {'valid': false, 'reason': 'This booking is already completed'},
    );
  }
  if (booking['checkedIn'] == true) {
    return Response.json(
      statusCode: 409,
      body: {
        'valid': false,
        'reason': 'Ticket already used',
        'checkedInAt': (booking['checkedInAt'] as DateTime?)?.toIso8601String(),
      },
    );
  }

  await bookings.updateOne(
    where.eq('ticketCode', code),
    modify.set('checkedIn', true).set('checkedInAt', DateTime.now().toUtc()),
  );

  return Response.json(
    body: {
      'valid': true,
      'bookingId': booking['bookingId'],
      'type': booking['type'],
      'title': booking['title'],
      'passenger': booking['passenger'],
      'details': booking['details'],
    },
  );
}
