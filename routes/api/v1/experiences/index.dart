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
  final experiences = db.collection('experiences');

  final params = context.request.uri.queryParameters;
  var selector = where;

  final provinceId = int.tryParse(params['provinceId'] ?? '');
  if (provinceId != null) selector = selector.eq('provinceId', provinceId);

  final category = params['category'];
  if (category != null) selector = selector.eq('category', category);

  final maxPrice = num.tryParse(params['maxPrice'] ?? '');
  if (maxPrice != null) selector = selector.lte('priceUsd', maxPrice);

  final results = await experiences.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (e) => {
              'id': e['experienceId'],
              'name': e['name'],
              'category': e['category'],
              'provinceId': e['provinceId'],
              'heroImage': e['heroImage'],
              'priceUsd': e['priceUsd'],
              'durationHours': e['durationHours'],
            },
          )
          .toList(),
    },
  );
}
