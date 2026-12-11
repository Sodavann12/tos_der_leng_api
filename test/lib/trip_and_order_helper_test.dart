import 'package:test/test.dart';
import 'package:tos_der_leng_api/order_helper.dart';
import 'package:tos_der_leng_api/trip_helper.dart';

void main() {
  final days = [
    {
      'day': 1,
      'activities': [
        {'costUsd': 37},
        {'costUsd': 8},
      ],
    },
    {
      'day': 2,
      'activities': [
        {'costUsd': 25},
      ],
    },
  ];

  group('trip costs', () {
    test('adds up every activity', () {
      expect(calculateTripCost(days), 70);
    });

    test('gives a per-day breakdown', () {
      expect(costBreakdown(days), [
        {'day': 1, 'costUsd': 45},
        {'day': 2, 'costUsd': 25},
      ]);
    });

    test('ignores missing or non-numeric costs', () {
      final messy = [
        {
          'day': 1,
          'activities': [
            {'title': 'no cost'},
            {'costUsd': 'free'},
          ],
        },
        {'day': 2},
      ];
      expect(calculateTripCost(messy), 0);
    });

    test('an empty plan costs nothing', () {
      expect(calculateTripCost([]), 0);
    });
  });

  group('validateTripDates', () {
    test('no dates is fine', () {
      expect(validateTripDates(null, null), isNull);
    });

    test('a valid range is fine, including a single day', () {
      expect(validateTripDates('2026-12-01', '2026-12-03'), isNull);
      expect(validateTripDates('2026-12-01', '2026-12-01'), isNull);
    });

    test('one date on its own is rejected', () {
      expect(validateTripDates('2026-12-01', null), isNotNull);
      expect(validateTripDates(null, '2026-12-01'), isNotNull);
    });

    test('text that is not a date is rejected', () {
      expect(validateTripDates('soon', '2026-12-03'), isNotNull);
    });

    test('an end before the start is rejected', () {
      expect(validateTripDates('2026-12-05', '2026-12-01'), isNotNull);
    });
  });

  group('order helpers', () {
    test('round2 keeps two decimals', () {
      expect(round2(66.6666), 66.67);
      expect(round2(153), 153.0);
      expect(round2(170 * 10 / 100), 17.0);
    });

    test('parseDay reads a date as UTC midnight', () {
      expect(parseDay('2026-12-01'), DateTime.utc(2026, 12, 1));
      expect(parseDay('2026-12-01T15:30:00'), DateTime.utc(2026, 12, 1));
    });

    test('parseDay returns null for anything else', () {
      expect(parseDay('nope'), isNull);
      expect(parseDay(20261201), isNull);
      expect(parseDay(null), isNull);
    });
  });
}
