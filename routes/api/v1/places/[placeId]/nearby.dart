import 'dart:math';
import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String placeId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(placeId);
  if (id == null) {
    return Response.json(statusCode: 400, body: {'error': 'Invalid place ID'});
  }

  final db = context.read<Db>();
  final places = db.collection('places');

  final currentPlace = await places.findOne(where.eq('placeId', id));
  if (currentPlace == null) {
    return Response.json(statusCode: 404, body: {'error': 'Place not found'});
  }

  final lat = currentPlace['lat'] as num;
  final lon = currentPlace['lon'] as num;

  // Get all other places in the same province
  final candidates = await places
      .find(
        where.eq('provinceId', currentPlace['provinceId']).ne('placeId', id),
      )
      .toList();

  // Calculate distance and sort by nearest
  final withDistance =
      candidates.map((p) {
        final distanceKm = _haversineDistance(
          lat.toDouble(),
          lon.toDouble(),
          (p['lat'] as num).toDouble(),
          (p['lon'] as num).toDouble(),
        );
        return {'place': p, 'distanceKm': distanceKm};
      }).toList()..sort(
        (a, b) =>
            (a['distanceKm']! as double).compareTo(b['distanceKm']! as double),
      );

  return Response.json(
    body: {
      'data': withDistance.map((entry) {
        final p = entry['place']! as Map<String, dynamic>;
        return {
          'id': p['placeId'],
          'name': p['name'],
          'category': p['category'],
          'heroImage': p['heroImage'],
          'distanceKm': (entry['distanceKm']! as double).toStringAsFixed(1),
        };
      }).toList(),
    },
  );
}

// Haversine formula: calculates distance in km between two lat/lon points
double _haversineDistance(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371;
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);

  final a =
      sin(dLat / 2) * sin(dLat / 2) +
      cos(_toRadians(lat1)) *
          cos(_toRadians(lat2)) *
          sin(dLon / 2) *
          sin(dLon / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));

  return earthRadiusKm * c;
}

double _toRadians(double degree) => degree * pi / 180;
