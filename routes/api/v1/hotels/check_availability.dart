import 'dart:convert';
import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final roomId = body['roomId'] as int?;
  final checkInStr = body['checkIn'] as String?;
  final checkOutStr = body['checkOut'] as String?;

  if (roomId == null || checkInStr == null || checkOutStr == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'roomId, checkIn, and checkOut are required'},
    );
  }

  final checkIn = DateTime.tryParse(checkInStr);
  final checkOut = DateTime.tryParse(checkOutStr);

  if (checkIn == null || checkOut == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'checkIn and checkOut must be valid dates (YYYY-MM-DD)'},
    );
  }

  if (!checkOut.isAfter(checkIn)) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'checkOut must be after checkIn'},
    );
  }

  final db = context.read<Db>();
  final rooms = db.collection('rooms');

  final room = await rooms.findOne(where.eq('roomId', roomId));
  if (room == null) {
    return Response.json(statusCode: 404, body: {'error': 'Room not found'});
  }

  final bookedRanges = (room['bookedDateRanges'] as List?) ?? [];

  var isAvailable = true;
  for (final range in bookedRanges) {
    final bookedIn = DateTime.parse(range['checkIn'] as String);
    final bookedOut = DateTime.parse(range['checkOut'] as String);

    // Overlap check: requested range conflicts if it starts before the
    // existing booking ends AND ends after the existing booking starts.
    final overlaps = checkIn.isBefore(bookedOut) && checkOut.isAfter(bookedIn);
    if (overlaps) {
      isAvailable = false;
      break;
    }
  }

  return Response.json(
    body: {
      'roomId': roomId,
      'checkIn': checkInStr,
      'checkOut': checkOutStr,
      'available': isAvailable,
    },
  );
}
