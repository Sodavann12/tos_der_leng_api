import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/payment_helper.dart';
import 'package:tos_der_leng_api/payway_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final auth = getAuthPayload(context);
  final userId = auth?['userId'] as String?;
  final email = auth?['email'] as String?;

  if (userId == null || email == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final int orderId;
  try {
    final body =
        jsonDecode(await context.request.body()) as Map<String, dynamic>;
    orderId = body['orderId'] as int;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Body must be like {"orderId": 1}'},
    );
  }

  final db = context.read<Db>();
  final orders = db.collection('orders');
  final payments = db.collection('payments');

  final order = await orders.findOne(
    where.eq('orderId', orderId).eq('userId', userId),
  );

  if (order == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Order not found'},
    );
  }

  if (order['status'] != 'pending') {
    return Response.json(
      statusCode: 409,
      body: {'error': 'This order is already ${order['status']}'},
    );
  }

  final now = DateTime.now().toUtc();
  final orderExpiry = order['expiresAt'] as DateTime;

  if (now.isAfter(orderExpiry)) {
    await orders.updateOne(
      where.eq('orderId', orderId).eq('userId', userId),
      modify.set('status', 'expired'),
    );

    return Response.json(
      statusCode: 409,
      body: {'error': 'This order has expired. Create a new order.'},
    );
  }

  final provider = selectedPaymentProvider();

  // Reuse an existing valid payment when it already has its QR.
  final existing = await payments.findOne(
    where.eq('orderId', orderId).eq('userId', userId).eq('status', 'waiting'),
  );

  if (existing != null && (existing['expiresAt'] as DateTime).isAfter(now)) {
    final hasQr = existing['provider'] == 'payway'
        ? existing['qrString'] != null
        : existing['khqr'] != null;

    if (hasQr) {
      return Response.json(body: paymentToJson(existing));
    }
  }

  // Expire any previous waiting payment for this order.
  await payments.updateMany(
    where.eq('orderId', orderId).eq('userId', userId).eq('status', 'waiting'),
    modify.set('status', 'expired'),
  );

  final amount = order['totalUsd'] as num;
  final tenMinutes = now.add(const Duration(minutes: 10));
  final expiresAt = tenMinutes.isBefore(orderExpiry) ? tenMinutes : orderExpiry;

  final transactionId = generateTransactionId();
  print('PAYWAY TRANSACTION ID: $transactionId');

  final payment = <String, dynamic>{
    'transactionId': transactionId,
    'orderId': orderId,
    'userId': userId,
    'userEmail': email,
    'amountUsd': amount,
    'currency': 'USD',
    'status': 'waiting',
    'createdAt': now,
    'expiresAt': expiresAt,
    'provider': provider,
  };

  if (provider == 'payway') {
    // Use the application transaction ID as PayWay's transaction ID.
    payment['providerOrderId'] = transactionId;

    try {
      final qr = await generatePayWayQr(
        tranId: transactionId,
        amountUsd: amount,
        email: email,
      );

      payment['qrString'] = qr.qrString;
      payment['qrImage'] = qr.qrImage;
      payment['abapayDeeplink'] = qr.abapayDeeplink;
    } on PayWayException catch (e) {
      return Response.json(
        statusCode: 502,
        body: {
          'error': 'Could not generate PayWay QR',
          'message': e.message,
        },
      );
    }
  } else {
    payment['khqr'] =
        'SIMULATED-KHQR|$transactionId|${amount.toStringAsFixed(2)}|USD';
  }

  final result = await payments.insertOne(payment);

  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to create payment'},
    );
  }

  return Response.json(
    statusCode: 201,
    body: paymentToJson(payment),
  );
}
