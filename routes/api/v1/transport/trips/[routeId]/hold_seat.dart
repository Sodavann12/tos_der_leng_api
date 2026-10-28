import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';

Future<Response> onRequest(RequestContext context, String routeId) async {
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

  final id = int.tryParse(routeId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid route ID'});
  }

  final List<String> requested;
  try {
    final body =
        jsonDecode(await context.request.body()) as Map<String, dynamic>;
    requested = (body['seatNumbers'] as List).cast<String>();
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Body must be like {"seatNumbers": ["A1", "A2"]}'},
    );
  }
  if (requested.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'seatNumbers cannot be empty'},
    );
  }

  final db = context.read<Db>();
  final routes = db.collection('transport_routes');

  final route = await routes.findOne(where.eq('routeId', id));
  if (route == null) {
    return Response.json(statusCode: 404, body: {'error': 'Route not found'});
  }

  final seats = (route['seats'] as List).cast<Map<String, dynamic>>();
  final now = DateTime.now().toUtc();

  // Free any holds that have already expired
  for (final seat in seats) {
    if (seat['status'] == 'held' && seat['heldUntil'] != null) {
      final heldUntil = DateTime.parse(seat['heldUntil'] as String);
      if (now.isAfter(heldUntil)) {
        seat['status'] = 'available';
        seat['heldBy'] = null;
        seat['heldUntil'] = null;
      }
    }
  }

  // All-or-nothing: check every requested seat before holding any
  final unavailable = <String>[];
  final targets = <Map<String, dynamic>>[];
  for (final number in requested) {
    final seat = seats.where((s) => s['seatNumber'] == number).firstOrNull;
    if (seat == null) {
      return Response.json(
        statusCode: 404,
        body: {'error': 'Seat $number does not exist'},
      );
    }
    final heldByMe = seat['status'] == 'held' && seat['heldBy'] == userId;
    if (seat['status'] == 'available' || heldByMe) {
      targets.add(seat);
    } else {
      unavailable.add(number);
    }
  }

  if (unavailable.isNotEmpty) {
    return Response.json(
      statusCode: 409,
      body: {
        'error': 'Some seats are not available',
        'unavailableSeats': unavailable,
      },
    );
  }

  final heldUntil = now.add(const Duration(minutes: 10));
  for (final seat in targets) {
    seat['status'] = 'held';
    seat['heldBy'] = userId;
    seat['heldUntil'] = heldUntil.toIso8601String();
  }

  await routes.updateOne(
    where.eq('routeId', id),
    modify.set('seats', seats),
  );

  return Response.json(
    body: {
      'message': 'Seats held for 10 minutes',
      'routeId': id,
      'seatNumbers': requested,
      'heldUntil': heldUntil.toIso8601String(),
    },
  );
}
