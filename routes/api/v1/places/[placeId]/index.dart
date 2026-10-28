import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String placeId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(placeId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid place ID'});
  }

  final db = context.read<Db>();
  final places = db.collection('places');

  final place = await places.findOne(where.eq('placeId', id));

  if (place == null) {
    return Response.json(statusCode: 404, body: {'error': 'Place not found'});
  }

  return Response.json(
    body: {
      'id': place['placeId'],
      'provinceId': place['provinceId'],
      'name': place['name'],
      'category': place['category'],
      'description': place['description'],
      'heroImage': place['heroImage'],
      'openingHours': place['openingHours'],
      'entranceFeeUsd': place['entranceFeeUsd'],
    },
  );
}
