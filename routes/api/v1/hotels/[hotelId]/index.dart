import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String hotelId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(hotelId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid hotel ID'},
    );
  }

  final db = context.read<Db>();
  final hotels = db.collection('hotels');

  final hotel = await hotels.findOne(where.eq('hotelId', id));
  if (hotel == null) {
    return Response.json(statusCode: 404, body: {'error': 'Hotel not found'});
  }

  return Response.json(
    body: {
      'id': hotel['hotelId'],
      'name': hotel['name'],
      'starRating': hotel['starRating'],
      'amenities': hotel['amenities'],
      'address': hotel['address'],
      'heroImage': hotel['heroImage'],
      'description': hotel['description'],
      'provinceId': hotel['provinceId'],
    },
  );
}
