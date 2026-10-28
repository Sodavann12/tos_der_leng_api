import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/booking_helper.dart';
import 'package:tos_der_leng_api/db_helper.dart';
import 'package:tos_der_leng_api/order_helper.dart';

/// Re-checks live inventory for a paid order. Returns null when every item
/// can still be fulfilled, otherwise a human-readable reason.
Future<String?> findFulfillmentProblem(
  Db db,
  Map<String, dynamic> order,
) async {
  final userId = order['userId'] as String;
  final items = (order['items'] as List).cast<Map<String, dynamic>>();
  final now = DateTime.now().toUtc();

  for (final item in items) {
    final problem = switch (item['type']) {
      'hotel' => await _hotelProblem(db, item),
      'transport' => await _transportProblem(db, item, userId, now),
      _ => await _experienceProblem(db, item),
    };
    if (problem != null) return problem;
  }
  return null;
}

Future<String?> _hotelProblem(Db db, Map<String, dynamic> item) async {
  final room = await db
      .collection('rooms')
      .findOne(where.eq('roomId', item['roomId']));
  if (room == null) return 'The room no longer exists';

  final checkIn = parseDay(item['checkIn'])!;
  final checkOut = parseDay(item['checkOut'])!;
  final booked = (room['bookedDateRanges'] as List? ?? <dynamic>[])
      .cast<Map<String, dynamic>>();
  for (final range in booked) {
    final bookedIn = parseDay(range['checkIn'])!;
    final bookedOut = parseDay(range['checkOut'])!;
    if (checkIn.isBefore(bookedOut) && checkOut.isAfter(bookedIn)) {
      return '${item['title']} is no longer available for those dates';
    }
  }
  return null;
}

Future<String?> _transportProblem(
  Db db,
  Map<String, dynamic> item,
  String userId,
  DateTime now,
) async {
  final route = await db
      .collection('transport_routes')
      .findOne(where.eq('routeId', item['routeId']));
  if (route == null) return 'The route no longer exists';

  final seats = (route['seats'] as List).cast<Map<String, dynamic>>();
  for (final number in (item['seatNumbers'] as List).cast<String>()) {
    final seat = seats.where((s) => s['seatNumber'] == number).firstOrNull;
    if (seat == null) return 'Seat $number no longer exists';
    if (!_seatUsableBy(seat, userId, now)) {
      return 'Seat $number was taken by someone else';
    }
  }
  return null;
}

bool _seatUsableBy(Map<String, dynamic> seat, String userId, DateTime now) {
  final status = seat['status'];
  if (status == 'available') return true;
  if (status == 'held') {
    if (seat['heldBy'] == userId) return true;
    final until = seat['heldUntil'] == null
        ? null
        : DateTime.tryParse(seat['heldUntil'] as String);
    return until != null && !until.isAfter(now); // someone else's hold expired
  }
  return false; // already booked
}

Future<String?> _experienceProblem(Db db, Map<String, dynamic> item) async {
  final experience = await db
      .collection('experiences')
      .findOne(where.eq('experienceId', item['experienceId']));
  if (experience == null) return 'The experience no longer exists';

  final slots = (experience['slots'] as List).cast<Map<String, dynamic>>();
  final slot = slots
      .where((s) => s['date'] == item['date'] && s['time'] == item['time'])
      .firstOrNull;
  if (slot == null) return 'That departure no longer exists';

  final available = (slot['capacity'] as int) - (slot['booked'] as int);
  if ((item['participants'] as int) > available) {
    return '${item['title']} no longer has enough spots';
  }
  return null;
}

/// Turns a paid order into bookings and takes the inventory.
/// Returns the new booking IDs.
Future<List<int>> fulfillOrder(
  Db db,
  Map<String, dynamic> order,
  String email,
) async {
  final items = (order['items'] as List).cast<Map<String, dynamic>>();
  final bookings = db.collection('bookings');
  final percent = order['discountPercent'] as int;
  final total = order['totalUsd'] as num;
  final now = DateTime.now().toUtc();

  final ids = <int>[];
  num allocated = 0;
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    // The discount is split across bookings; the last one absorbs rounding
    final share = i == items.length - 1
        ? round2(total - allocated)
        : round2((item['subtotalUsd'] as num) * (100 - percent) / 100);
    allocated += share;

    final bookingId = await nextId(bookings, 'bookingId');
    await bookings.insertOne({
      'bookingId': bookingId,
      'userId': order['userId'],
      'orderId': order['orderId'],
      'type': item['type'],
      'title': item['title'],
      'status': 'Upcoming',
      'startsAt': item['startsAt'],
      'totalUsd': share,
      'passenger': {'email': email},
      'details': _detailsFor(item),
      'inventory': _inventoryFor(item),
      'ticketCode': generateTicketCode(),
      'checkedIn': false,
      'createdAt': now,
    });
    await _reserve(db, item, bookingId);
    ids.add(bookingId);
  }
  return ids;
}

Map<String, dynamic> _detailsFor(Map<String, dynamic> item) {
  switch (item['type']) {
    case 'hotel':
      return {
        'checkIn': item['checkIn'],
        'checkOut': item['checkOut'],
        'nights': item['quantity'],
        'guests': item['guests'],
      };
    case 'transport':
      return {'seatNumbers': item['seatNumbers']};
    default:
      return {
        'date': item['date'],
        'time': item['time'],
        'participants': item['participants'],
        'meetingPoint': item['meetingPoint'],
      };
  }
}

/// What this booking took, so cancel can give it back.
Map<String, dynamic> _inventoryFor(Map<String, dynamic> item) {
  switch (item['type']) {
    case 'hotel':
      return {'type': 'hotel', 'roomId': item['roomId']};
    case 'transport':
      return {
        'type': 'transport',
        'routeId': item['routeId'],
        'seatNumbers': item['seatNumbers'],
      };
    default:
      return {
        'type': 'experience',
        'experienceId': item['experienceId'],
        'date': item['date'],
        'time': item['time'],
        'participants': item['participants'],
      };
  }
}

Future<void> _reserve(Db db, Map<String, dynamic> item, int bookingId) async {
  if (item['type'] == 'hotel') {
    await db
        .collection('rooms')
        .updateOne(
          where.eq('roomId', item['roomId']),
          modify.push('bookedDateRanges', {
            'checkIn': item['checkIn'],
            'checkOut': item['checkOut'],
            'bookingId': bookingId,
          }),
        );
  } else if (item['type'] == 'transport') {
    final routes = db.collection('transport_routes');
    final route = await routes.findOne(where.eq('routeId', item['routeId']));
    final seats = (route!['seats'] as List).cast<Map<String, dynamic>>();
    final chosen = (item['seatNumbers'] as List).cast<String>();
    for (final seat in seats) {
      if (chosen.contains(seat['seatNumber'])) {
        seat['status'] = 'booked';
        seat['heldBy'] = null;
        seat['heldUntil'] = null;
        seat['bookingId'] = bookingId;
      }
    }
    await routes.updateOne(
      where.eq('routeId', item['routeId']),
      modify.set('seats', seats),
    );
  } else {
    final experiences = db.collection('experiences');
    final experience = await experiences.findOne(
      where.eq('experienceId', item['experienceId']),
    );
    final slots = (experience!['slots'] as List).cast<Map<String, dynamic>>();
    final slot = slots.firstWhere(
      (s) => s['date'] == item['date'] && s['time'] == item['time'],
    );
    slot['booked'] = (slot['booked'] as int) + (item['participants'] as int);
    await experiences.updateOne(
      where.eq('experienceId', item['experienceId']),
      modify.set('slots', slots),
    );
  }
}

/// Gives a cancelled booking's seats, room dates or spots back.
Future<void> restoreInventory(Db db, Map<String, dynamic> booking) async {
  final inv = booking['inventory'] as Map<String, dynamic>?;
  if (inv == null) return; // seeded demo bookings never took inventory

  if (inv['type'] == 'hotel') {
    await db
        .collection('rooms')
        .updateOne(
          where.eq('roomId', inv['roomId']),
          modify.pull('bookedDateRanges', {'bookingId': booking['bookingId']}),
        );
  } else if (inv['type'] == 'transport') {
    final routes = db.collection('transport_routes');
    final route = await routes.findOne(where.eq('routeId', inv['routeId']));
    if (route == null) return;
    final seats = (route['seats'] as List).cast<Map<String, dynamic>>();
    for (final seat in seats) {
      if (seat['bookingId'] == booking['bookingId']) {
        seat['status'] = 'available';
        seat['bookingId'] = null;
      }
    }
    await routes.updateOne(
      where.eq('routeId', inv['routeId']),
      modify.set('seats', seats),
    );
  } else {
    final experiences = db.collection('experiences');
    final experience = await experiences.findOne(
      where.eq('experienceId', inv['experienceId']),
    );
    if (experience == null) return;
    final slots = (experience['slots'] as List).cast<Map<String, dynamic>>();
    for (final slot in slots) {
      if (slot['date'] == inv['date'] && slot['time'] == inv['time']) {
        final booked = (slot['booked'] as int) - (inv['participants'] as int);
        slot['booked'] = booked < 0 ? 0 : booked;
      }
    }
    await experiences.updateOne(
      where.eq('experienceId', inv['experienceId']),
      modify.set('slots', slots),
    );
  }
}
