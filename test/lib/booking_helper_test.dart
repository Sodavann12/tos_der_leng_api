import 'package:test/test.dart';
import 'package:tos_der_leng_api/booking_helper.dart';

void main() {
  group('refundPercent', () {
    final now = DateTime.utc(2026, 12, 1, 12);

    test('full refund more than 48 hours before the start', () {
      expect(refundPercent(now.add(const Duration(hours: 72)), now), 100);
      expect(
        refundPercent(now.add(const Duration(hours: 48, minutes: 1)), now),
        100,
      );
    });

    test('half refund inside 48 hours, including exactly 48', () {
      expect(refundPercent(now.add(const Duration(hours: 48)), now), 50);
      expect(refundPercent(now.add(const Duration(hours: 24)), now), 50);
      expect(refundPercent(now.add(const Duration(minutes: 1)), now), 50);
    });

    test('no refund once the booking has started', () {
      expect(refundPercent(now, now), 0);
      expect(refundPercent(now.subtract(const Duration(minutes: 1)), now), 0);
    });
  });

  group('generateTicketCode', () {
    final format = RegExp(r'^TDL-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$');

    test('matches TDL-XXXX-XXXX without look-alike characters', () {
      for (var i = 0; i < 200; i++) {
        expect(generateTicketCode(), matches(format));
      }
    });

    test('codes are different each time', () {
      final codes = {for (var i = 0; i < 200; i++) generateTicketCode()};
      expect(codes.length, 200);
    });
  });
}
