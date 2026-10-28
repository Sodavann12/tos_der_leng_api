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

  final db = context.read<Db>();
  final routes = db.collection('transport_routes');

  final route = await routes.findOne(where.eq('routeId', id));
  if (route == null) {
    return Response.json(statusCode: 404, body: {'error': 'Route not found'});
  }

  final seats = (route['seats'] as List).cast<Map<String, dynamic>>();

  // Only seats currently held by THIS user can be released
  final released = <String>[];
  final notReleased = <String>[];
  for (final number in requested) {
    final seat = seats.where((s) => s['seatNumber'] == number).firstOrNull;
    if (seat != null && seat['status'] == 'held' && seat['heldBy'] == userId) {
      seat['status'] = 'available';
      seat['heldBy'] = null;
      seat['heldUntil'] = null;
      released.add(number);
    } else {
      notReleased.add(number);
    }
  }

  if (released.isNotEmpty) {
    await routes.updateOne(
      where.eq('routeId', id),
      modify.set('seats', seats),
    );
  }

  return Response.json(
    body: {'released': released, 'notReleased': notReleased},
  );
}
