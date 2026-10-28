import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/payment_helper.dart';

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

  final payments = context.read<Db>().collection('payments');
  final payment = await payments.findOne(
    where.eq('transactionId', transactionId).eq('userId', userId),
  );
  if (payment == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Transaction not found'},
    );
  }

  // The QR code stops working after its time limit
  if (payment['status'] == 'waiting' &&
      DateTime.now().toUtc().isAfter(payment['expiresAt'] as DateTime)) {
    await payments.updateOne(
      where.eq('transactionId', transactionId),
      modify.set('status', 'expired'),
    );
    payment['status'] = 'expired';
  }

  return Response.json(body: paymentToJson(payment));
}
