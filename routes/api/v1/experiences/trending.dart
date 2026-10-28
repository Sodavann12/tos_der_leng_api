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
  final results = await db
      .collection('experiences')
      .find(where.eq('trending', true))
      .toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (e) => {
              'id': e['experienceId'],
              'name': e['name'],
              'category': e['category'],
              'heroImage': e['heroImage'],
              'priceUsd': e['priceUsd'],
            },
          )
          .toList(),
    },
  );
}
