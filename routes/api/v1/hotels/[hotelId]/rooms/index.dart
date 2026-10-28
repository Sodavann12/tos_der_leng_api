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
  final rooms = db.collection('rooms');

  final results = await rooms.find(where.eq('hotelId', id)).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (r) => {
              'id': r['roomId'],
              'roomType': r['roomType'],
              'bedConfig': r['bedConfig'],
              'maxGuests': r['maxGuests'],
              'pricePerNightUsd': r['pricePerNightUsd'],
            },
          )
          .toList(),
    },
  );
}
