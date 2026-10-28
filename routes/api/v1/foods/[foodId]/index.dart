import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String foodId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(foodId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid food ID'});
  }

  final db = context.read<Db>();
  final foods = db.collection('foods');

  final food = await foods.findOne(where.eq('foodId', id));
  if (food == null) {
    return Response.json(statusCode: 404, body: {'error': 'Food not found'});
  }

  return Response.json(
    body: {
      'id': food['foodId'],
      'name': food['name'],
      'category': food['category'],
      'description': food['description'],
      'heroImage': food['heroImage'],
      'originStory': food['originStory'],
      'flavorProfile': food['flavorProfile'],
      'typicalPriceUsd': food['typicalPriceUsd'],
    },
  );
}
