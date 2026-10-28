import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/trip_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final trips = context.read<Db>().collection('trips');

  if (context.request.method == HttpMethod.get) {
    return _listTrips(context, trips, userId);
  }
  if (context.request.method == HttpMethod.post) {
    return _createTrip(context, trips, userId);
  }
  return Response.json(
    statusCode: 405,
    body: {'error': 'Method not allowed'},
  );
}

Future<Response> _listTrips(
  RequestContext context,
  DbCollection trips,
  String userId,
) async {
  var selector = where.eq('userId', userId);
  final status = context.request.uri.queryParameters['status'];
  if (status != null) selector = selector.eq('status', status);

  final results = await trips.find(selector).toList();

  return Response.json(
    body: {
      'data': results
          .map(
            (t) => {
              'id': t['tripId'],
              'title': t['title'],
              'destination': t['destination'],
              'startDate': t['startDate'],
              'endDate': t['endDate'],
              'status': t['status'],
              'estimatedCostUsd': t['estimatedCostUsd'],
            },
          )
          .toList(),
    },
  );
}

Future<Response> _createTrip(
  RequestContext context,
  DbCollection trips,
  String userId,
) async {
  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final title = body['title'];
  final destination = body['destination'];
  if (title is! String || title.isEmpty || destination is! String) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'title and destination are required'},
    );
  }

  final status = (body['status'] as String?) ?? 'Draft';
  if (!tripStatuses.contains(status)) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'status must be one of: ${tripStatuses.join(', ')}'},
    );
  }

  final startDate = body['startDate'] as String?;
  final endDate = body['endDate'] as String?;
  final dateError = validateTripDates(startDate, endDate);
  if (dateError != null) {
    return Response.json(statusCode: 400, body: {'error': dateError});
  }

  final days = body['days'] ?? <dynamic>[];
  if (days is! List) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'days must be a list'},
    );
  }

  final now = DateTime.now().toUtc();
  final tripId = await nextTripId(trips);

  final result = await trips.insertOne({
    'tripId': tripId,
    'userId': userId,
    'title': title,
    'destination': destination,
    'startDate': startDate,
    'endDate': endDate,
    'status': status,
    'notes': body['notes'] ?? '',
    'days': days,
    'estimatedCostUsd': calculateTripCost(days),
    'createdAt': now,
    'updatedAt': now,
  });

  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to save trip'},
    );
  }

  return Response.json(
    statusCode: 201,
    body: {'message': 'Trip saved', 'id': tripId},
  );
}
