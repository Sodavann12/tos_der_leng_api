import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  return Response.json(
    statusCode: 501,
    body: {
      'error': 'AI itinerary generation is not implemented yet',
      'status': 'planned',
      'expectedRequest': {
        'destination': 'Siem Reap',
        'days': 3,
        'budgetUsd': 300,
        'travelStyle': 'adventure',
      },
    },
  );
}
