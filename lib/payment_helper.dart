import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/fulfillment_helper.dart';
import 'package:tos_der_leng_api/notification_helper.dart';

/// Payment statuses: waiting, processing, completed, expired, failed.
String generateTransactionId() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final random = Random.secure();
  final code = List.generate(
    10,
    (_) => chars[random.nextInt(chars.length)],
  ).join();
  return 'TXN-$code';
}

/// Checks the webhook signature: HMAC-SHA256 of the raw body, hex encoded.
bool signatureMatches(String rawBody, String? signature, String secret) {
  if (signature == null) return false;
  final expected = Hmac(
    sha256,
    utf8.encode(secret),
  ).convert(utf8.encode(rawBody)).toString();
  final given = signature.trim().toLowerCase();
  if (given.length != expected.length) return false;

  // Compare every character so timing does not reveal where it differs
  var diff = 0;
  for (var i = 0; i < expected.length; i++) {
    diff |= expected.codeUnitAt(i) ^ given.codeUnitAt(i);
  }
  return diff == 0;
}

Map<String, dynamic> paymentToJson(Map<String, dynamic> p) {
  return {
    'transactionId': p['transactionId'],
    'orderId': p['orderId'],
    'status': p['status'],
    'amountUsd': p['amountUsd'],
    'currency': 'USD',
    if (p['provider'] != null) 'provider': p['provider'],
    if (p['checkoutUrl'] != null) 'checkoutUrl': p['checkoutUrl'],
    if (p['approveUrl'] != null) 'approveUrl': p['approveUrl'],
    if (p['khqr'] != null) 'khqr': p['khqr'],
    if (p['qrString'] != null) 'qrString': p['qrString'],
    if (p['qrImage'] != null) 'qrImage': p['qrImage'],
    if (p['abapayDeeplink'] != null) 'abapayDeeplink': p['abapayDeeplink'],
    'expiresAt': (p['expiresAt'] as DateTime).toIso8601String(),
    if (p['bookingIds'] != null) 'bookingIds': p['bookingIds'],
    if (p['failureReason'] != null) 'message': p['failureReason'],
  };
}

class PaymentOutcome {
  PaymentOutcome(this.status, this.body);
  final int status;
  final Map<String, dynamic> body;
}

Future<void> _updatePayment(
  DbCollection payments,
  String transactionId,
  Map<String, Object?> fields,
) async {
  var mod = modify.set('updatedAt', DateTime.now().toUtc());
  for (final entry in fields.entries) {
    mod = mod.set(entry.key, entry.value);
  }
  await payments.updateOne(where.eq('transactionId', transactionId), mod);
}


Future<PaymentOutcome> _processPaymentResult(
  Db db,
  String transactionId, {
  required bool success,
  required num amountUsd,
}) async {
  final payments = db.collection('payments');
  final orders = db.collection('orders');

  final payment = await payments.findOne(
    where.eq('transactionId', transactionId),
  );
  if (payment == null) {
    return PaymentOutcome(404, {'error': 'Unknown transaction'});
  }

  final claim = await payments.updateOne(
    where.eq('transactionId', transactionId).oneFrom(
      'status',
      ['waiting', 'expired'],
    ),
    modify.set('status', 'processing'),
  );
  if (claim.nModified != 1) {
    return PaymentOutcome(200, {
      'message': 'Already processed',
      'status': payment['status'],
    });
  }

  if (!success) {
    await _updatePayment(payments, transactionId, {
      'status': 'failed',
      'failureReason': 'The payment was declined',
    });
    return PaymentOutcome(200, {'status': 'failed'});
  }

  final expected = payment['amountUsd'] as num;
  if ((amountUsd - expected).abs() > 0.009) {
    await _updatePayment(payments, transactionId, {
      'status': 'failed',
      'failureReason': 'Amount paid does not match the order total',
    });
    return PaymentOutcome(400, {'error': 'Amount does not match the order'});
  }

  final order = await orders.findOne(where.eq('orderId', payment['orderId']));
  if (order == null || order['status'] != 'pending') {
    await _updatePayment(payments, transactionId, {
      'status': 'failed',
      'failureReason':
          'Payment received but the order is no longer open. '
          'A refund will be issued.',
    });
    return PaymentOutcome(200, {'status': 'failed'});
  }

  final problem = await findFulfillmentProblem(db, order);
  if (problem != null) {
    await _updatePayment(payments, transactionId, {
      'status': 'failed',
      'failureReason':
          'Payment received but $problem. A refund will be issued.',
    });
    await orders.updateOne(
      where.eq('orderId', order['orderId']),
      modify.set('status', 'failed'),
    );
    return PaymentOutcome(200, {'status': 'failed'});
  }

  final bookingIds = await fulfillOrder(
    db,
    order,
    payment['userEmail'] as String,
  );

  await orders.updateOne(
    where.eq('orderId', order['orderId']),
    modify.set('status', 'paid').set('bookingIds', bookingIds),
  );
  await _updatePayment(payments, transactionId, {
    'status': 'completed',
    'bookingIds': bookingIds,
    'paidAt': DateTime.now().toUtc(),
  });

  return PaymentOutcome(200, {
    'status': 'completed',
    'orderId': order['orderId'],
    'bookingIds': bookingIds,
  });
}

Future<PaymentOutcome> processPaymentResult(
  Db db,
  String transactionId, {
  required bool success,
  required num amountUsd,
}) async {
  final outcome = await _processPaymentResult(
    db,
    transactionId,
    success: success,
    amountUsd: amountUsd,
  );
  if (outcome.status == 404 || outcome.body['message'] == 'Already processed') {
    return outcome;
  }

  final payment = await db
      .collection('payments')
      .findOne(where.eq('transactionId', transactionId));
  final userId = payment?['userId'] as String?;
  if (payment == null || userId == null) return outcome;

  if (payment['status'] == 'completed') {
    final count = (payment['bookingIds'] as List).length;
    await createNotification(
      db,
      userId: userId,
      type: 'booking',
      title: 'Booking confirmed',
      message:
          'Payment received for order #${payment['orderId']}. '
          '$count booking(s) are ready. Open Bookings to see your tickets.',
    );
  } else if (payment['status'] == 'failed') {
    await createNotification(
      db,
      userId: userId,
      type: 'payment',
      title: 'Payment failed',
      message:
          (payment['failureReason'] as String?) ??
          'Your payment could not be completed.',
    );
  }
  return outcome;
}
