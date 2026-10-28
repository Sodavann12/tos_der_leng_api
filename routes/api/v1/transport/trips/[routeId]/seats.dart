import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String routeId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(routeId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid route ID'},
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

  // Auto-release any expired holds before returning the seat map
  var needsUpdate = false;
  for (final seat in seats) {
    if (seat['status'] == 'held' && seat['heldUntil'] != null) {
      final heldUntil = DateTime.parse(seat['heldUntil'] as String);
      if (now.isAfter(heldUntil)) {
        seat['status'] = 'available';
        seat['heldBy'] = null;
        seat['heldUntil'] = null;
        needsUpdate = true;
      }
    }
  }

  if (needsUpdate) {
    await routes.updateOne(
      where.eq('routeId', id),
      modify.set('seats', seats),
    );
  }

  return Response.json(
    body: {
      'routeId': id,
      'seats': seats
          .map((s) => {'seatNumber': s['seatNumber'], 'status': s['status']})
          .toList(),
    },
  );
}
