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

  final results = await provinces.find(where.eq('trending', true)).toList();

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
