import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/trip_helper.dart';

Future<Response> onRequest(RequestContext context, String tripId) async {
  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final id = int.tryParse(tripId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid trip ID'});
  }

  final trips = context.read<Db>().collection('trips');

  // A trip is only visible to the user who created it
  SelectorBuilder ownTrip() => where.eq('tripId', id).eq('userId', userId);

  final trip = await trips.findOne(ownTrip());
  if (trip == null) {
    return Response.json(statusCode: 404, body: {'error': 'Trip not found'});
  }

  switch (context.request.method) {
    case HttpMethod.get:
      return Response.json(body: tripToJson(trip));

    case HttpMethod.put:
      final Map<String, dynamic> body;
      try {
        body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
      } catch (_) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Invalid JSON body'},
        );
      }

      if (body.containsKey('title') &&
          (body['title'] is! String || (body['title'] as String).isEmpty)) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'title cannot be empty'},
        );
      }

      if (body.containsKey('status') &&
          !tripStatuses.contains(body['status'])) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'status must be one of: ${tripStatuses.join(', ')}'},
        );
      }

      // Check the dates as they will be after the update
      final dateError = validateTripDates(
        (body['startDate'] ?? trip['startDate']) as String?,
        (body['endDate'] ?? trip['endDate']) as String?,
      );
      if (dateError != null) {
        return Response.json(statusCode: 400, body: {'error': dateError});
      }

      var mod = modify.set('updatedAt', DateTime.now().toUtc());
      for (final field in [
        'title',
        'destination',
        'startDate',
        'endDate',
        'status',
        'notes',
      ]) {
        if (body.containsKey(field)) mod = mod.set(field, body[field]);
      }

      // Sending a new "days" list is how activities get reordered
      if (body.containsKey('days')) {
        final days = body['days'];
        if (days is! List) {
          return Response.json(
            statusCode: 400,
            body: {'error': 'days must be a list'},
          );
        }
        mod = mod
            .set('days', days)
            .set('estimatedCostUsd', calculateTripCost(days));
      }

      await trips.updateOne(ownTrip(), mod);

      final updated = await trips.findOne(ownTrip());
      return Response.json(
        body: {'message': 'Trip updated', 'trip': tripToJson(updated!)},
      );

    case HttpMethod.delete:
      await trips.deleteOne(ownTrip());
      return Response.json(body: {'message': 'Trip deleted'});

    // ignore: no_default_cases
    default:
      return Response.json(
        statusCode: 405,
        body: {'error': 'Method not allowed'},
      );
  }
}
