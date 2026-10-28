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
  final foods = db.collection('foods');

  final category = context.request.uri.queryParameters['category'];
  final selector = category != null ? where.eq('category', category) : where;

  final results = await foods.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (f) => {
              'id': f['foodId'],
              'name': f['name'],
              'category': f['category'],
              'heroImage': f['heroImage'],
              'typicalPriceUsd': f['typicalPriceUsd'],
            },
          )
          .toList(),
    },
  );
}
