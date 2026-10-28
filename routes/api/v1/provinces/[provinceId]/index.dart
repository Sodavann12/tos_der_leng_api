import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String provinceId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(provinceId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid province ID'},
    );
  }

  final db = context.read<Db>();
  final provinces = db.collection('provinces');

  final province = await provinces.findOne(where.eq('provinceId', id));

  if (province == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Province not found'},
    );
  }

  return Response.json(
    body: {
      'id': province['provinceId'],
      'name': province['name'],
      'region': province['region'],
      'description': province['description'],
      'heroImage': province['heroImage'],
      'highlights': province['highlights'],
    },
  );
}
