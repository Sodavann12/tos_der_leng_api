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
  final restaurants = db.collection('restaurants');

  final queryParams = context.request.uri.queryParameters;
  final provinceId = queryParams['provinceId'];
  final cuisineType = queryParams['cuisineType'];

  var selector = where;
  if (provinceId != null) {
    final id = int.tryParse(provinceId);
    if (id != null) selector = selector.eq('provinceId', id);
  }
  if (cuisineType != null) {
    selector = selector.eq('cuisineType', cuisineType);
  }

  final results = await restaurants.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (r) => {
              'id': r['restaurantId'],
              'name': r['name'],
              'cuisineType': r['cuisineType'],
              'priceRange': r['priceRange'],
              'provinceId': r['provinceId'],
            },
          )
          .toList(),
    },
  );
}
