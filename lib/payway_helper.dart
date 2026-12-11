import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http;

const _sandboxPurchaseUrl =
    'https://checkout-sandbox.payway.com.kh/api/payment-gateway/v1/payments/purchase';

class PayWayException implements Exception {
  PayWayException(this.message);
  final String message;

  @override
  String toString() => 'PayWayException: $message';
}

class PayWayForm {
  PayWayForm(this.action, this.fields);
  final String action;
  final Map<String, String> fields;
}

class PayWayStatus {
  PayWayStatus(this.state, [this.paidUsd = 0]);

  final String state;
  final num paidUsd;
}

class PayWayQr {
  PayWayQr({
    required this.qrString,
    required this.qrImage,
    this.abapayDeeplink,
  });

  final String qrString;
  final String qrImage;
  final String? abapayDeeplink;
}

DotEnv _env() => DotEnv(includePlatformEnvironment: true)..load();

bool paywayConfigured() {
  final env = _env();
  return (env['PAYWAY_MERCHANT_ID'] ?? '').isNotEmpty &&
      (env['PAYWAY_API_KEY'] ?? '').isNotEmpty;
}

String selectedPaymentProvider() {
  if (_env()['PAYMENT_PROVIDER'] == 'simulated') return 'simulated';
  return paywayConfigured() ? 'payway' : 'simulated';
}

String publicBaseUrl() {
  final url = _env()['PUBLIC_BASE_URL'] ?? 'http://localhost:8080';
  return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}

const _hashOrder = [
  'req_time',
  'merchant_id',
  'tran_id',
  'amount',
  'items',
  'shipping',
  'firstname',
  'lastname',
  'email',
  'phone',
  'type',
  'payment_option',
  'return_url',
  'cancel_url',
  'continue_success_url',
  'return_deeplink',
  'currency',
  'custom_fields',
  'return_params',
  'payout',
  'lifetime',
  'additional_params',
  'google_pay_token',
  'skip_success_page',
];

const _qrHashOrder = [
  'req_time',
  'merchant_id',
  'tran_id',
  'amount',
  'items',
  'first_name',
  'last_name',
  'email',
  'phone',
  'purchase_type',
  'payment_option',
  'callback_url',
  'return_deeplink',
  'currency',
  'custom_fields',
  'return_params',
  'payout',
  'lifetime',
  'qr_image_template',
];

String _sign(String apiKey, List<String> values) {
  final key = utf8.encode(apiKey);
  final data = utf8.encode(values.join());
  return base64Encode(Hmac(sha512, key).convert(data).bytes);
}

String _reqTime() {
  final t = DateTime.now().toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}${two(t.month)}${two(t.day)}${two(t.hour)}'
      '${two(t.minute)}${two(t.second)}';
}

Future<PayWayQr> generatePayWayQr({
  required String tranId,
  required num amountUsd,
  required String email,
}) async {
  final env = _env();
  final merchantId = env['PAYWAY_MERCHANT_ID'] ?? '';
  final apiKey = env['PAYWAY_API_KEY'] ?? '';
  final qrUrl = env['PAYWAY_QR_URL'] ?? '';

  if (merchantId.isEmpty || apiKey.isEmpty || qrUrl.isEmpty) {
    throw PayWayException('PayWay QR configuration is incomplete');
  }

  final callbackUrl = '${publicBaseUrl()}/api/v1/payments/payway/callback';
  final reqTime = _reqTime();
  final amount = amountUsd.toStringAsFixed(2);
  final items = base64Encode(
    utf8.encode(
      jsonEncode([
        {
          'name': 'Order payment',
          'quantity': 1,
          'price': amountUsd,
        },
      ]),
    ),
  );
  final encodedCallback = base64Encode(utf8.encode(callbackUrl));

  final values = <String, String>{
    'req_time': reqTime,
    'merchant_id': merchantId,
    'tran_id': tranId,
    'amount': amount,
    'items': items,
    'first_name': '',
    'last_name': '',
    'email': email,
    'phone': '',
    'purchase_type': 'purchase',
    'payment_option': 'abapay_khqr',
    'callback_url': encodedCallback,
    'return_deeplink': '',
    'currency': 'USD',
    'custom_fields': '',
    'return_params': '',
    'payout': '',
    'lifetime': '10',
    'qr_image_template': 'template3_color',
  };

  final hash = _sign(apiKey, [
    for (final name in _qrHashOrder) values[name] ?? '',
  ]);

  final Map<String, dynamic> responseData;
  try {
    final requestBody = {
      ...values,
      'amount': amount,
      'return_deeplink': null,
      'custom_fields': null,
      'return_params': null,
      'payout': null,
      'lifetime': 10,
      'hash': hash,
    };

    final encodedRequestBody = jsonEncode(requestBody);

    print('PAYWAY REQUEST BODY: $encodedRequestBody');

    final response = await http.post(
      Uri.parse(qrUrl),
      headers: {'Content-Type': 'application/json'},
      body: encodedRequestBody,
    );

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw PayWayException('Invalid QR response from PayWay');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PayWayException(
        'PayWay QR request failed (HTTP ${response.statusCode}): '
        '${decoded['status']?['message'] ?? 'Unknown error'}',
      );
    }

    responseData = decoded;
  } on PayWayException {
    rethrow;
  } catch (e) {
    throw PayWayException('Could not generate PayWay QR: $e');
  }

  final status = responseData['status'];
  if (status is! Map || '${status['code']}' != '0') {
    throw PayWayException(
      'PayWay QR generation failed: ${status is Map ? status['message'] : 'Unknown error'}',
    );
  }

  final qrString = responseData['qrString'];
  final qrImage = responseData['qrImage'];

  if (qrString is! String || qrImage is! String) {
    throw PayWayException('PayWay did not return a valid QR code');
  }

  return PayWayQr(
    qrString: qrString,
    qrImage: qrImage,
    abapayDeeplink: responseData['abapay_deeplink'] as String?,
  );
}

PayWayForm buildPayWayForm({required String tranId, required num amountUsd}) {
  final env = _env();
  final merchantId = env['PAYWAY_MERCHANT_ID'] ?? '';
  final apiKey = env['PAYWAY_API_KEY'] ?? '';

  final values = <String, String>{
    'req_time': _reqTime(),
    'merchant_id': merchantId,
    'tran_id': tranId,
    'amount': amountUsd.toStringAsFixed(2),
    'currency': 'USD',
  };
  final option = env['PAYWAY_PAYMENT_OPTION'] ?? '';
  if (option.isNotEmpty) values['payment_option'] = option;

  final hash = _sign(apiKey, [
    for (final name in _hashOrder) values[name] ?? '',
  ]);

  return PayWayForm(
    env['PAYWAY_BASE_URL'] ?? _sandboxPurchaseUrl,
    {...values, 'hash': hash},
  );
}

String _checkUrl(DotEnv env) {
  final purchase = env['PAYWAY_BASE_URL'] ?? _sandboxPurchaseUrl;
  return purchase.replaceFirst(RegExp(r'/purchase/?$'), '/check-transaction-2');
}

Future<PayWayStatus> checkPayWayTransaction(String tranId) async {
  final env = _env();
  final merchantId = env['PAYWAY_MERCHANT_ID'] ?? '';
  final apiKey = env['PAYWAY_API_KEY'] ?? '';
  final reqTime = _reqTime();

  final http.Response response;
  try {
    response = await http.post(
      Uri.parse(_checkUrl(env)),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'req_time': reqTime,
        'merchant_id': merchantId,
        'tran_id': tranId,
        'hash': _sign(apiKey, [reqTime, merchantId, tranId]),
      }),
    );
  } catch (e) {
    throw PayWayException('Could not reach PayWay: $e');
  }

  final Map<String, dynamic> top;
  try {
    top = jsonDecode(response.body) as Map<String, dynamic>;
  } catch (_) {
    throw PayWayException(
      'PayWay sent an unreadable reply (HTTP ${response.statusCode})',
    );
  }

  final inner = top['data'] as Map<String, dynamic>?;
  final status = (top['status'] ?? inner?['status']) as Map<String, dynamic>?;
  final code = '${status?['code']}';

  if (code == '6') return PayWayStatus('pending');
  if (code != '00' || inner == null) {
    throw PayWayException(
      'PayWay check failed (code $code: ${status?['message']})',
    );
  }

  final statusCode = inner['payment_status_code'] as int?;
  if (statusCode == 0 && inner['payment_status'] == 'APPROVED') {
    return PayWayStatus('approved', (inner['original_amount'] as num?) ?? 0);
  }
  if (statusCode == 2) return PayWayStatus('pending');
  return PayWayStatus('failed');
}
