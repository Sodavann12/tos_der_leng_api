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

  return Response.json(
    body: {
      'id': route['routeId'],
      'operator': route['operator'],
      'type': route['type'],
      'origin': route['origin'],
      'destination': route['destination'],
      'departureTerminal': route['departureTerminal'],
      'arrivalTerminal': route['arrivalTerminal'],
      'departureTime': route['departureTime'],
      'arrivalTime': route['arrivalTime'],
      'priceUsd': route['priceUsd'],
      'baggagePolicy': route['baggagePolicy'],
    },
  );
}
