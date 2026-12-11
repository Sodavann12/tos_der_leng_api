import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/payway_helper.dart';

const htmlEscape = HtmlEscape();

Future<Response> onRequest(
  RequestContext context,
  String transactionId,
) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405, body: 'Method not allowed');
  }

  final payment = await context
      .read<Db>()
      .collection('payments')
      .findOne(
        where.eq('transactionId', transactionId).eq('provider', 'payway'),
      );
  if (payment == null) {
    return _page(404, 'Payment not found', 'This payment link is not valid.');
  }
  if (payment['status'] != 'waiting' ||
      DateTime.now().toUtc().isAfter(payment['expiresAt'] as DateTime)) {
    return _page(
      409,
      'Payment link expired',
      'Go back to the app and start a new payment.',
    );
  }

  final form = buildPayWayForm(
    tranId: payment['providerOrderId'] as String,
    amountUsd: payment['amountUsd'] as num,
  );
  final inputs = form.fields.entries
      .map(
        (e) =>
            '<input type="hidden" name="${htmlEscape.convert(e.key)}" '
            'value="${htmlEscape.convert(e.value)}">',
      )
      .join();

  final html =
      '<!doctype html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>Redirecting to PayWay</title></head>'
      '<body onload="document.getElementById(\'pay\').submit()" '
      'style="font-family:sans-serif;max-width:32rem;margin:3rem auto;'
      'padding:0 1rem">'
      '<p>Redirecting you to PayWay...</p>'
      '<form id="pay" method="POST" enctype="multipart/form-data" '
      'action="${htmlEscape.convert(form.action)}">$inputs'
      '<noscript><button type="submit">Continue to PayWay</button></noscript>'
      '</form></body></html>';

  return Response(
    body: html,
    headers: {'content-type': 'text/html; charset=utf-8'},
  );
}

Response _page(int status, String title, String text) {
  final html =
      '<!doctype html><html><head><meta charset="utf-8">'
      '<title>${htmlEscape.convert(title)}</title></head>'
      '<body style="font-family:sans-serif;max-width:32rem;margin:3rem auto;'
      'padding:0 1rem"><h1>${htmlEscape.convert(title)}</h1>'
      '<p>${htmlEscape.convert(text)}</p></body></html>';
  return Response(
    statusCode: status,
    body: html,
    headers: {'content-type': 'text/html; charset=utf-8'},
  );
}
