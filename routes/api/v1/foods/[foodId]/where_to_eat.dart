import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String foodId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(foodId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid food ID'});
  }

  final db = context.read<Db>();
  final restaurants = db.collection('restaurants');

  final results = await restaurants
      .find(where.eq('servesFoodIds', id))
      .toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (r) => {
              'id': r['restaurantId'],
              'name': r['name'],
              'cuisineType': r['cuisineType'],
              'priceRange': r['priceRange'],
              'address': r['address'],
            },
          )
          .toList(),
    },
  );
}
