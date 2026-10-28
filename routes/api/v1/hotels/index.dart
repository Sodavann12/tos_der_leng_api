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
  final hotels = db.collection('hotels');

  final queryParams = context.request.uri.queryParameters;
  final provinceId = queryParams['provinceId'];
  final minStars = queryParams['minStars'];

  var selector = where;
  if (provinceId != null) {
    final id = int.tryParse(provinceId);
    if (id != null) selector = selector.eq('provinceId', id);
  }
  if (minStars != null) {
    final stars = int.tryParse(minStars);
    if (stars != null) selector = selector.gte('starRating', stars);
  }

  final results = await hotels.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (h) => {
              'id': h['hotelId'],
              'name': h['name'],
              'starRating': h['starRating'],
              'provinceId': h['provinceId'],
              'heroImage': h['heroImage'],
            },
          )
          .toList(),
    },
  );
}
