import 'package:mongo_dart/mongo_dart.dart';

const tripStatuses = ['Draft', 'Upcoming', 'Completed'];

/// Next numeric trip ID (highest existing ID + 1).
Future<int> nextTripId(DbCollection trips) async {
  final last = await trips
      .find(where.sortBy('tripId', descending: true).limit(1))
      .toList();
  if (last.isEmpty) return 1;
  return (last.first['tripId'] as int) + 1;
}

/// Sum of every activity's costUsd across the given days.
num calculateTripCost(List<dynamic> days) {
  num total = 0;
  for (final day in days) {
    final activities = (day as Map)['activities'] as List? ?? [];
    for (final activity in activities) {
      final cost = (activity as Map)['costUsd'];
      if (cost is num) total += cost;
    }
  }
  return total;
}

/// Cost per day, for the estimated cost breakdown.
List<Map<String, dynamic>> costBreakdown(List<dynamic> days) {
  return [
    for (final day in days)
      {
        'day': (day as Map)['day'],
        'costUsd': calculateTripCost([day]),
      },
  ];
}

/// Returns an error message, or null if the dates are fine.
String? validateTripDates(String? startStr, String? endStr) {
  if (startStr == null && endStr == null) return null;
  if (startStr == null || endStr == null) {
    return 'startDate and endDate must be provided together';
  }
  final start = DateTime.tryParse(startStr);
  final end = DateTime.tryParse(endStr);
  if (start == null || end == null) {
    return 'Dates must be valid (YYYY-MM-DD)';
  }
  if (end.isBefore(start)) return 'endDate cannot be before startDate';
  return null;
}

/// The full trip as returned by GET and PUT.
Map<String, dynamic> tripToJson(Map<String, dynamic> trip) {
  final days = (trip['days'] as List?) ?? [];
  return {
    'id': trip['tripId'],
    'title': trip['title'],
    'destination': trip['destination'],
    'startDate': trip['startDate'],
    'endDate': trip['endDate'],
    'status': trip['status'],
    'notes': trip['notes'],
    'days': days,
    'estimatedCostUsd': trip['estimatedCostUsd'],
    'costBreakdown': costBreakdown(days),
    'updatedAt': (trip['updatedAt'] as DateTime?)?.toIso8601String(),
  };
}
