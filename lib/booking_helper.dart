import 'dart:math';

import 'package:mongo_dart/mongo_dart.dart';

const bookingStatuses = ['Upcoming', 'Completed', 'Cancelled'];

/// Ticket code like TDL-K7M2-9PQX (no 0/O/1/I, so it is easy to read out).
String generateTicketCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final random = Random.secure();
  String block() =>
      List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
  return 'TDL-${block()}-${block()}';
}

/// Refund policy: 100% more than 48 hours before the start,
/// 50% inside 48 hours, nothing once it has started.
int refundPercent(DateTime startsAt, DateTime now) {
  final remaining = startsAt.difference(now);
  if (remaining > const Duration(hours: 48)) return 100;
  if (remaining > Duration.zero) return 50;
  return 0;
}

/// A booking is only visible to the user who made it.
Future<Map<String, dynamic>?> findOwnBooking(
  DbCollection bookings,
  int bookingId,
  String userId,
) {
  return bookings.findOne(
    where.eq('bookingId', bookingId).eq('userId', userId),
  );
}

Map<String, dynamic> bookingSummary(Map<String, dynamic> b) {
  return {
    'id': b['bookingId'],
    'type': b['type'],
    'title': b['title'],
    'status': b['status'],
    'startsAt': (b['startsAt'] as DateTime).toIso8601String(),
    'totalUsd': b['totalUsd'],
  };
}

Map<String, dynamic> refundToJson(Map<String, dynamic> refund) {
  final requestedAt = refund['requestedAt'] as DateTime;
  final amount = refund['amountUsd'] as num;
  final expectedBy = requestedAt.add(const Duration(days: 3));

  // Simulated processing: refunds "complete" 3 days after the request
  String status;
  if (amount == 0) {
    status = 'No refund due';
  } else if (DateTime.now().toUtc().isAfter(expectedBy)) {
    status = 'Refunded';
  } else {
    status = 'Processing';
  }

  return {
    'status': status,
    'percent': refund['percent'],
    'amountUsd': amount,
    'requestedAt': requestedAt.toIso8601String(),
    'expectedBy': expectedBy.toIso8601String(),
  };
}

Map<String, dynamic> bookingDetails(Map<String, dynamic> b) {
  final refund = b['refund'] as Map<String, dynamic>?;
  return {
    ...bookingSummary(b),
    'passenger': b['passenger'],
    'details': b['details'],
    'checkedIn': b['checkedIn'] ?? false,
    'createdAt': (b['createdAt'] as DateTime).toIso8601String(),
    if (refund != null) 'refund': refundToJson(refund),
  };
}
