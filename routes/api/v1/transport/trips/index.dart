import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final db = context.read<Db>();
  final routes = db.collection('transport_routes');

  final queryParams = context.request.uri.queryParameters;
  final origin = queryParams['origin'];
  final destination = queryParams['destination'];
  final type = queryParams['type'];

  var selector = where;
  if (origin != null) selector = selector.eq('origin', origin);
  if (destination != null) selector = selector.eq('destination', destination);
  if (type != null) selector = selector.eq('type', type);

  final results = await routes.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (r) => {
              'id': r['routeId'],
              'operator': r['operator'],
              'type': r['type'],
              'origin': r['origin'],
              'destination': r['destination'],
              'departureTime': r['departureTime'],
              'arrivalTime': r['arrivalTime'],
              'priceUsd': r['priceUsd'],
            },
          )
          .toList(),
    },
  );
}
