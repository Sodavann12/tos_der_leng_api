
import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';

Future<Response> onRequest(
  RequestContext context,
  String routeId,
) async {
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
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid route ID'},
    );
  }

  final List<String> requested;

  try {
    final body = jsonDecode(await context.request.body())
        as Map<String, dynamic>;

    requested = (body['seatNumbers'] as List).cast<String>();
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {
        'error': 'Body must be like {"seatNumbers": ["A1", "A2"]}',
      },
    );
  }

  if (requested.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'seatNumbers cannot be empty'},
    );
  }

  if (requested.toSet().length != requested.length) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Duplicate seat numbers are not allowed'},
    );
  }

  final db = context.read<Db>();
  final routes = db.collection('transport_routes');

  final route = await routes.findOne(where.eq('routeId', id));

  if (route == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Route not found'},
    );
  }

  final released = <String>[];
  final notReleased = <String>[];

  for (final number in requested) {
    final result = await routes.updateOne(
      {
        'routeId': id,
        'seats': {
          r'$elemMatch': {
            'seatNumber': number,
            'status': 'held',
            'heldBy': userId,
          },
        },
      },
      modify
    .set('seats.\$.status', 'available')
    .set('seats.\$.heldBy', null)
    .set('seats.\$.heldUntil', null),
    );

    if (result.nMatched > 0) {
      released.add(number);
    } else {
      notReleased.add(number);
    }
  }

  return Response.json(
    body: {
      'released': released,
      'notReleased': notReleased,
    },
  );
}
