import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/db_helper.dart';
import 'package:tos_der_leng_api/order_helper.dart';
import 'package:tos_der_leng_api/promo_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final rawItems = body['items'];
  if (rawItems is! List || rawItems.isEmpty || rawItems.length > maxCartItems) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'items must be a list of 1 to $maxCartItems cart items'},
    );
  }

  final db = context.read<Db>();

  // Validate and price every item. One bad item rejects the whole cart.
  final items = <Map<String, dynamic>>[];
  for (var i = 0; i < rawItems.length; i++) {
    final raw = rawItems[i];
    if (raw is! Map<String, dynamic>) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Item ${i + 1} must be an object'},
      );
    }
    final result = await buildOrderItem(db, raw, userId);
    if (result.item == null) {
      return Response.json(
        statusCode: result.status,
        body: {'error': 'Item ${i + 1}: ${result.error}'},
      );
    }
    items.add(result.item!);
  }

  final subtotal = round2(
    items.fold<num>(0, (sum, item) => sum + (item['subtotalUsd'] as num)),
  );

  String? promoCode;
  var percent = 0;
  final rawPromo = body['promoCode'];
  if (rawPromo != null && rawPromo != '') {
    if (rawPromo is! String) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'promoCode must be text'},
      );
    }
    final check = await checkPromo(db, rawPromo);
    if (!check.valid) {
      return Response.json(
        statusCode: check.status,
        body: {'error': check.error},
      );
    }
    promoCode = check.code;
    percent = check.percent;
  }

  final discount = round2(subtotal * percent / 100);
  final total = round2(subtotal - discount);

  final orders = db.collection('orders');
  final now = DateTime.now().toUtc();
  final order = <String, dynamic>{
    'orderId': await nextId(orders, 'orderId'),
    'userId': userId,
    'items': items,
    'subtotalUsd': subtotal,
    'promoCode': promoCode,
    'discountPercent': percent,
    'discountUsd': discount,
    'totalUsd': total,
    'status': 'pending',
    'createdAt': now,
    'expiresAt': now.add(const Duration(minutes: 15)),
  };

  final result = await orders.insertOne(order);
  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to create order'},
    );
  }

  return Response.json(statusCode: 201, body: orderToJson(order));
}
