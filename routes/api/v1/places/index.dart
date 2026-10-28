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
  final places = db.collection('places');

  final queryParams = context.request.uri.queryParameters;
  final provinceId = queryParams['provinceId'];
  final category = queryParams['category'];

  var selector = where;
  if (provinceId != null) {
    final id = int.tryParse(provinceId);
    if (id != null) selector = selector.eq('provinceId', id);
  }
  if (category != null) {
    selector = selector.eq('category', category);
  }

  final results = await places.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (p) => {
              'id': p['placeId'],
              'name': p['name'],
              'category': p['category'],
              'provinceId': p['provinceId'],
              'heroImage': p['heroImage'],
            },
          )
          .toList(),
    },
  );
}
