import 'package:mongo_dart/mongo_dart.dart';

const maxCartItems = 10;

class ItemResult {
  ItemResult.ok(this.item) : error = null, status = 200;
  ItemResult.fail(this.error, [this.status = 400]) : item = null;

  final Map<String, dynamic>? item;
  final String? error;
  final int status;
}

double round2(num value) => double.parse(value.toStringAsFixed(2));

/// "2026-12-01" as a UTC midnight DateTime, or null if it is not a date.
DateTime? parseDay(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}

String _dayString(DateTime day) => day.toIso8601String().substring(0, 10);

/// Validates one cart item against the database and prices it.
/// Prices always come from the database, never from the request.
Future<ItemResult> buildOrderItem(
  Db db,
  Map<String, dynamic> raw,
  String userId,
) async {
  switch (raw['type']) {
    case 'hotel':
      return _hotelItem(db, raw);
    case 'transport':
      return _transportItem(db, raw, userId);
    case 'experience':
      return _experienceItem(db, raw);
    default:
      return ItemResult.fail('type must be hotel, transport or experience');
  }
}

Future<ItemResult> _hotelItem(Db db, Map<String, dynamic> raw) async {
  final roomId = raw['roomId'];
  final checkIn = parseDay(raw['checkIn']);
  final checkOut = parseDay(raw['checkOut']);
  final guests = raw['guests'] ?? 1;

  if (roomId is! int ||
      checkIn == null ||
      checkOut == null ||
      guests is! int ||
      guests < 1) {
    return ItemResult.fail(
      'hotel items need roomId, checkIn, checkOut (YYYY-MM-DD) and guests',
    );
  }
  if (!checkOut.isAfter(checkIn)) {
    return ItemResult.fail('checkOut must be after checkIn');
  }
  final now = DateTime.now().toUtc();
  if (checkIn.isBefore(DateTime.utc(now.year, now.month, now.day))) {
    return ItemResult.fail('checkIn cannot be in the past');
  }

  final room = await db.collection('rooms').findOne(where.eq('roomId', roomId));
  if (room == null) return ItemResult.fail('Room not found', 404);
  if (guests > (room['maxGuests'] as int)) {
    return ItemResult.fail('This room sleeps at most ${room['maxGuests']}');
  }

  final booked = (room['bookedDateRanges'] as List? ?? <dynamic>[])
      .cast<Map<String, dynamic>>();
  for (final range in booked) {
    final bookedIn = parseDay(range['checkIn'])!;
    final bookedOut = parseDay(range['checkOut'])!;
    if (checkIn.isBefore(bookedOut) && checkOut.isAfter(bookedIn)) {
      return ItemResult.fail('Room is not available for those dates', 409);
    }
  }

  final hotel = await db
      .collection('hotels')
      .findOne(where.eq('hotelId', room['hotelId']));
  final nights = checkOut.difference(checkIn).inDays;
  final price = room['pricePerNightUsd'] as num;

  return ItemResult.ok({
    'type': 'hotel',
    'title': '${hotel?['name'] ?? 'Hotel'} - ${room['roomType']}',
    'roomId': roomId,
    'hotelId': room['hotelId'],
    'checkIn': _dayString(checkIn),
    'checkOut': _dayString(checkOut),
    'guests': guests,
    'unitPriceUsd': price,
    'quantity': nights,
    'subtotalUsd': round2(price * nights),
    'startsAt': checkIn,
  });
}

Future<ItemResult> _transportItem(
  Db db,
  Map<String, dynamic> raw,
  String userId,
) async {
  final routeId = raw['routeId'];
  final seatNumbers = raw['seatNumbers'];
  if (routeId is! int ||
      seatNumbers is! List ||
      seatNumbers.isEmpty ||
      seatNumbers.any((s) => s is! String)) {
    return ItemResult.fail('transport items need routeId and seatNumbers');
  }

  final route = await db
      .collection('transport_routes')
      .findOne(where.eq('routeId', routeId));
  if (route == null) return ItemResult.fail('Route not found', 404);

  final now = DateTime.now().toUtc();
  final startsAt = DateTime.tryParse(route['departureTime'] as String);
  if (startsAt == null || !startsAt.isAfter(now)) {
    return ItemResult.fail('This departure has already left', 409);
  }

  final seats = (route['seats'] as List).cast<Map<String, dynamic>>();
  final chosen = seatNumbers.cast<String>().toSet().toList();
  for (final number in chosen) {
    final seat = seats.where((s) => s['seatNumber'] == number).firstOrNull;
    if (seat == null)
      return ItemResult.fail('Seat $number does not exist', 404);

    final heldUntil = seat['heldUntil'] == null
        ? null
        : DateTime.tryParse(seat['heldUntil'] as String);
    final heldByMe =
        seat['status'] == 'held' &&
        seat['heldBy'] == userId &&
        heldUntil != null &&
        heldUntil.isAfter(now);
    if (!heldByMe) {
      return ItemResult.fail(
        'Seat $number is not held by you. Use hold_seat first, then check out',
        409,
      );
    }
  }

  final price = route['priceUsd'] as num;
  return ItemResult.ok({
    'type': 'transport',
    'title':
        '${route['operator']}: ${route['origin']} to '
        '${route['destination']}',
    'routeId': routeId,
    'seatNumbers': chosen,
    'unitPriceUsd': price,
    'quantity': chosen.length,
    'subtotalUsd': round2(price * chosen.length),
    'startsAt': startsAt,
  });
}

Future<ItemResult> _experienceItem(Db db, Map<String, dynamic> raw) async {
  final experienceId = raw['experienceId'];
  final date = raw['date'];
  final time = raw['time'];
  final participants = raw['participants'] ?? 1;

  if (experienceId is! int ||
      date is! String ||
      time is! String ||
      participants is! int ||
      participants < 1) {
    return ItemResult.fail(
      'experience items need experienceId, date, time and participants',
    );
  }

  final experience = await db
      .collection('experiences')
      .findOne(where.eq('experienceId', experienceId));
  if (experience == null) return ItemResult.fail('Experience not found', 404);

  final slots = (experience['slots'] as List).cast<Map<String, dynamic>>();
  final slot = slots
      .where((s) => s['date'] == date && s['time'] == time)
      .firstOrNull;
  if (slot == null)
    return ItemResult.fail('No departure on $date at $time', 404);

  final available = (slot['capacity'] as int) - (slot['booked'] as int);
  if (participants > available) {
    return ItemResult.fail(
      available <= 0
          ? 'That departure is sold out'
          : 'Only $available spots left for that departure',
      409,
    );
  }

  final startsAt = DateTime.tryParse('${date}T$time:00Z');
  if (startsAt == null || !startsAt.isAfter(DateTime.now().toUtc())) {
    return ItemResult.fail('That departure is in the past', 409);
  }

  final price = experience['priceUsd'] as num;
  return ItemResult.ok({
    'type': 'experience',
    'title': experience['name'],
    'experienceId': experienceId,
    'date': date,
    'time': time,
    'participants': participants,
    'meetingPoint': experience['meetingPoint'],
    'unitPriceUsd': price,
    'quantity': participants,
    'subtotalUsd': round2(price * participants),
    'startsAt': startsAt,
  });
}

Map<String, dynamic> _jsonSafe(Map<String, dynamic> map) {
  return map.map<String, dynamic>(
    (key, value) => MapEntry<String, dynamic>(
      key,
      value is DateTime ? value.toIso8601String() : value,
    ),
  );
}

Map<String, dynamic> orderToJson(Map<String, dynamic> order) {
  final items = (order['items'] as List).cast<Map<String, dynamic>>();
  return {
    'orderId': order['orderId'],
    'status': order['status'],
    'items': items.map(_jsonSafe).toList(),
    'subtotalUsd': order['subtotalUsd'],
    'promoCode': order['promoCode'],
    'discountPercent': order['discountPercent'],
    'discountUsd': order['discountUsd'],
    'totalUsd': order['totalUsd'],
    'createdAt': (order['createdAt'] as DateTime).toIso8601String(),
    'expiresAt': (order['expiresAt'] as DateTime).toIso8601String(),
  };
}
