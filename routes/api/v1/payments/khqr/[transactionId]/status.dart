import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/payment_helper.dart';
import 'package:tos_der_leng_api/payway_helper.dart';

Future<Response> onRequest(
  RequestContext context,
  String transactionId,
) async {
  if (context.request.method != HttpMethod.get) {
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

  final db = context.read<Db>();
  final payments = db.collection('payments');
  final found = await payments.findOne(
    where.eq('transactionId', transactionId).eq('userId', userId),
  );
  if (found == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Transaction not found'},
    );
  }
  var payment = found;


  if (payment['status'] == 'waiting' &&
      DateTime.now().toUtc().isAfter(payment['expiresAt'] as DateTime)) {
    await payments.updateOne(
      where
          .eq('transactionId', transactionId)
          .eq('status', 'waiting'),
      modify
          .set('status', 'expired')
          .set('updatedAt', DateTime.now().toUtc()),
    );
    payment['status'] = 'expired';
  }

  final status = payment['status'];
  if (payment['provider'] == 'payway' &&
      (status == 'waiting' || status == 'expired')) {
    try {
      final result = await checkPayWayTransaction(
        payment['providerOrderId'] as String,
      );
      if (result.state == 'approved') {
        await processPaymentResult(
          db,
          transactionId,
          success: true,
          amountUsd: result.paidUsd,
        );
      } else if (result.state == 'failed' && status == 'waiting') {
        await processPaymentResult(
          db,
          transactionId,
          success: false,
          amountUsd: 0,
        );
      }
      payment =
          await payments.findOne(
            where.eq('transactionId', transactionId),
          ) ??
          payment;
    } on PayWayException catch (e) {
      return Response.json(
        body: {...paymentToJson(payment), 'checkError': e.message},
      );
    }
  }

  return Response.json(body: paymentToJson(payment));
}
