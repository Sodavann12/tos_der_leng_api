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
  final provinces = db.collection('provinces');

  final region = context.request.uri.queryParameters['region'];

  final query = region != null ? where.eq('region', region) : where;
  final results = await provinces.find(query).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (p) => {
              'id': p['provinceId'],
              'name': p['name'],
              'region': p['region'],
              'heroImage': p['heroImage'],
            },
          )
          .toList(),
    },
  );
}
