import 'package:mongo_dart/mongo_dart.dart';

class PromoCheck {
  PromoCheck.ok(this.code, this.percent) : error = null, status = 200;
  PromoCheck.fail(this.error, this.status) : code = null, percent = 0;

  final String? code;
  final int percent;
  final String? error;
  final int status;

  bool get valid => error == null;
}

Future<PromoCheck> checkPromo(Db db, String rawCode) async {
  final code = rawCode.trim().toUpperCase();
  final promo = await db.collection('promos').findOne(where.eq('code', code));

  if (promo == null) return PromoCheck.fail('Invalid promo code', 404);
  if (promo['active'] != true) {
    return PromoCheck.fail('This promo code is no longer active', 409);
  }
  final expiresAt = promo['expiresAt'] as DateTime?;
  if (expiresAt != null && DateTime.now().toUtc().isAfter(expiresAt)) {
    return PromoCheck.fail('This promo code has expired', 409);
  }
  return PromoCheck.ok(code, promo['percent'] as int);
}
