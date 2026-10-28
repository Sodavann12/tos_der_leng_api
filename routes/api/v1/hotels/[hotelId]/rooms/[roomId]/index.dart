import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(
  RequestContext context,
  String hotelId,
  String roomId,
) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final hId = int.tryParse(hotelId);
  final rId = int.tryParse(roomId);
  if (hId == null || rId == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid hotel or room ID'},
    );
  }

  final db = context.read<Db>();
  final rooms = db.collection('rooms');

  final room = await rooms.findOne(
    where.eq('hotelId', hId).eq('roomId', rId),
  );

  if (room == null) {
    return Response.json(statusCode: 404, body: {'error': 'Room not found'});
  }

  return Response.json(
    body: {
      'id': room['roomId'],
      'hotelId': room['hotelId'],
      'roomType': room['roomType'],
      'bedConfig': room['bedConfig'],
      'maxGuests': room['maxGuests'],
      'pricePerNightUsd': room['pricePerNightUsd'],
      'inclusions': room['inclusions'],
    },
  );
}
