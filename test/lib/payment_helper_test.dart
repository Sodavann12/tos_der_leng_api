import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:tos_der_leng_api/payment_helper.dart';

String sign(String body, String secret) =>
    Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(body)).toString();

void main() {
  const secret = 'test-secret';
  const body = '{"transactionId":"TXN-ABC","status":"success","amount":153}';

  group('signatureMatches', () {
    test('accepts a correct signature', () {
      expect(signatureMatches(body, sign(body, secret), secret), isTrue);
    });

    test('accepts upper-case hex with surrounding spaces', () {
      final signature = ' ${sign(body, secret).toUpperCase()} ';
      expect(signatureMatches(body, signature, secret), isTrue);
    });

    test('rejects a signature made with another secret', () {
      expect(signatureMatches(body, sign(body, 'other'), secret), isFalse);
    });

    test('rejects a body changed after signing', () {
      final signature = sign(body, secret);
      final tampered = body.replaceAll('153', '1');
      expect(signatureMatches(tampered, signature, secret), isFalse);
    });

    test('rejects a missing or malformed signature', () {
      expect(signatureMatches(body, null, secret), isFalse);
      expect(signatureMatches(body, '', secret), isFalse);
      expect(signatureMatches(body, 'abc123', secret), isFalse);
    });
  });

  group('generateTransactionId', () {
    test('has the TXN- prefix and 10 readable characters', () {
      final format = RegExp(r'^TXN-[A-HJ-NP-Z2-9]{10}$');
      for (var i = 0; i < 100; i++) {
        expect(generateTransactionId(), matches(format));
      }
    });
  });
}
