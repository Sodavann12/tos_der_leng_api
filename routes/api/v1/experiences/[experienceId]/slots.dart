import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(
  RequestContext context,
  String experienceId,
) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(experienceId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid experience ID'},
    );
  }

  final db = context.read<Db>();
  final experience = await db
      .collection('experiences')
      .findOne(where.eq('experienceId', id));

  if (experience == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Experience not found'},
    );
  }

  final date = context.request.uri.queryParameters['date'];
  var slots = (experience['slots'] as List).cast<Map<String, dynamic>>();
  if (date != null) {
    slots = slots.where((s) => s['date'] == date).toList();
  }

  return Response.json(
    body: {
      'experienceId': id,
      'slots': slots.map((s) {
        final capacity = s['capacity'] as int;
        final booked = s['booked'] as int;
        final available = capacity - booked;
        return {
          'date': s['date'],
          'time': s['time'],
          'capacity': capacity,
          'availableSpots': available,
          'soldOut': available <= 0,
        };
      }).toList(),
    },
  );
}
