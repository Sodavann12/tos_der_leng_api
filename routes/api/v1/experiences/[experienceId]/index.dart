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

  return Response.json(
    body: {
      'id': experience['experienceId'],
      'provinceId': experience['provinceId'],
      'name': experience['name'],
      'category': experience['category'],
      'description': experience['description'],
      'heroImage': experience['heroImage'],
      'priceUsd': experience['priceUsd'],
      'durationHours': experience['durationHours'],
      'itinerary': experience['itinerary'],
      'inclusions': experience['inclusions'],
      'guideLanguages': experience['guideLanguages'],
      'meetingPoint': experience['meetingPoint'],
    },
  );
}
