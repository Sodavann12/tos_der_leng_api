import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String restaurantId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(restaurantId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid restaurant ID'},
    );
  }

  final db = context.read<Db>();
  final restaurants = db.collection('restaurants');

  final restaurant = await restaurants.findOne(where.eq('restaurantId', id));
  if (restaurant == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Restaurant not found'},
    );
  }

  return Response.json(
    body: {
      'id': restaurant['restaurantId'],
      'name': restaurant['name'],
      'cuisineType': restaurant['cuisineType'],
      'priceRange': restaurant['priceRange'],
      'address': restaurant['address'],
      'menuHighlights': restaurant['menuHighlights'],
      'provinceId': restaurant['provinceId'],
    },
  );
}
