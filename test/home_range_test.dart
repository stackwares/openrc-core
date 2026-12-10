import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/features/transactions/home_range.dart';

void main() {
  final today = DateTime(2026, 12, 11);

  group('presets', () {
    test('resolve relative to today', () {
      HomeRange p(HomeRangePreset preset) =>
          HomeRange.preset(preset, today: today);
      expect(p(HomeRangePreset.last7Days).start, DateTime(2026, 12, 5));
      expect(p(HomeRangePreset.last7Days).dayCount, 7);
      expect(p(HomeRangePreset.last30Days).dayCount, 30);
      expect(p(HomeRangePreset.last90Days).dayCount, 90);
      expect(p(HomeRangePreset.thisMonth).start, DateTime(2026, 12));
      expect(p(HomeRangePreset.thisMonth).end, today);
      expect(p(HomeRangePreset.lastMonth).start, DateTime(2026, 11));
      expect(p(HomeRangePreset.lastMonth).end, DateTime(2026, 11, 30));
    });

    test('last month across a new year', () {
      final r = HomeRange.preset(
        HomeRangePreset.lastMonth,
        today: DateTime(2027, 1, 3),
      );
      expect(r.start, DateTime(2026, 12));
      expect(r.end, DateTime(2026, 12, 31));
    });

    test('roll forward with the date; custom ranges stay put', () {
      final r = HomeRange.preset(HomeRangePreset.last7Days, today: today);
      final next = r.resolvedOn(DateTime(2026, 12, 12));
      expect(next.end, DateTime(2026, 12, 12));
      expect(next.preset, HomeRangePreset.last7Days);

      final custom = HomeRange.custom(
        DateTime(2026, 10, 3),
        DateTime(2026, 10, 9),
        today: today,
      );
      expect(custom.resolvedOn(DateTime(2026, 12, 12)), custom);
    });
  });

  group('custom', () {
    test('orders, clamps to today and to the longest range', () {
      final r = HomeRange.custom(
        DateTime(2026, 12, 20),
        DateTime(2026, 12, 1),
        today: today,
      );
      expect(r.start, DateTime(2026, 12));
      expect(r.end, today);

      final long = HomeRange.custom(
        DateTime(2025, 1, 1),
        DateTime(2026, 6, 30),
        today: today,
      );
      expect(long.dayCount, HomeRange.maxDays);
      expect(long.end, DateTime(2026, 6, 30));
    });

    test('becomes the matching preset', () {
      final r = HomeRange.custom(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
        today: today,
      );
      expect(r.preset, HomeRangePreset.lastMonth);
    });
  });

  group('shifted', () {
    test('rolling ranges step by their length and snap back', () {
      final r = HomeRange.preset(HomeRangePreset.last7Days, today: today);
      final back = r.shifted(-1, today: today)!;
      expect(back.start, DateTime(2026, 11, 28));
      expect(back.end, DateTime(2026, 12, 4));
      expect(back.preset, isNull);
      expect(back.shifted(1, today: today), r);
    });

    test('months step by month', () {
      final r = HomeRange.preset(HomeRangePreset.thisMonth, today: today);
      final nov = r.shifted(-1, today: today)!;
      expect(nov.preset, HomeRangePreset.lastMonth);
      final oct = nov.shifted(-1, today: today)!;
      expect(oct.start, DateTime(2026, 10));
      expect(oct.end, DateTime(2026, 10, 31));
      expect(oct.title(today: today), 'October');
      expect(nov.shifted(1, today: today), r);
    });

    test('nothing newer than today', () {
      final r = HomeRange.preset(HomeRangePreset.last30Days, today: today);
      expect(r.shifted(1, today: today), isNull);
    });

    test('forward never passes today', () {
      final r = HomeRange.custom(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 8),
        today: today,
      );
      final next = r.shifted(1, today: today)!;
      expect(next.end, today);
      expect(next.dayCount, r.dayCount);
    });
  });

  test('titles stay short', () {
    expect(
      HomeRange.preset(
        HomeRangePreset.last7Days,
        today: today,
      ).title(today: today),
      '7 days',
    );
    expect(
      HomeRange.preset(
        HomeRangePreset.thisMonth,
        today: today,
      ).title(today: today),
      'December',
    );
    expect(
      HomeRange.custom(
        DateTime(2025, 3, 1),
        DateTime(2025, 3, 31),
        today: today,
      ).title(today: today),
      'Mar 2025',
    );
    expect(
      HomeRange.custom(
        DateTime(2026, 11, 3),
        DateTime(2026, 11, 10),
        today: today,
      ).title(today: today),
      '8 days',
    );
  });

  test('previous period is the same length right before', () {
    final r = HomeRange.preset(HomeRangePreset.last7Days, today: today);
    final p = r.previousPeriod;
    expect(p.end, DateTime(2026, 12, 4));
    expect(p.dayCount, 7);
  });

  test('day keys newest first, across a DST change', () {
    final r = HomeRange.custom(
      DateTime(2026, 3, 7),
      DateTime(2026, 3, 9),
      today: today,
    );
    expect(r.dayKeysNewestFirst, ['2026-03-09', '2026-03-08', '2026-03-07']);
    expect(r.containsKey('2026-03-08'), isTrue);
    expect(r.containsKey('2026-03-10'), isFalse);
  });

  test('dates', () {
    expect(
      HomeRange.custom(
        DateTime(2026, 12, 5),
        today,
        today: today,
      ).dates(today: today),
      'Dec 5 – 11',
    );
    expect(
      HomeRange.custom(
        DateTime(2026, 11, 28),
        DateTime(2026, 12, 4),
        today: today,
      ).dates(today: today, withYear: true),
      'Nov 28 – Dec 4, 2026',
    );
    expect(
      HomeRange.custom(
        DateTime(2025, 12, 20),
        DateTime(2026, 1, 4),
        today: today,
      ).dates(today: today),
      'Dec 20, 2025 – Jan 4, 2026',
    );
  });
}
