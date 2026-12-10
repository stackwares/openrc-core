import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:openrc/features/transactions/transactions_common.dart';

/// Ready-made ranges for the Home tab. Each one is relative to today, so a
/// range picked yesterday as "Last 7 days" still means the last 7 days.
enum HomeRangePreset {
  last7Days,
  last30Days,
  thisMonth,
  lastMonth,
  last90Days;

  String get label => switch (this) {
    HomeRangePreset.last7Days => 'transactions.range.last7Days'.tr(),
    HomeRangePreset.last30Days => 'transactions.range.last30Days'.tr(),
    HomeRangePreset.thisMonth => 'transactions.range.thisMonth'.tr(),
    HomeRangePreset.lastMonth => 'transactions.range.lastMonth'.tr(),
    HomeRangePreset.last90Days => 'transactions.range.last90Days'.tr(),
  };

  /// Inclusive local days this preset covers on [today].
  (DateTime, DateTime) resolve(DateTime today) {
    final t = DateUtils.dateOnly(today);
    return switch (this) {
      HomeRangePreset.last7Days => (DateUtils.addDaysToDate(t, -6), t),
      HomeRangePreset.last30Days => (DateUtils.addDaysToDate(t, -29), t),
      HomeRangePreset.last90Days => (DateUtils.addDaysToDate(t, -89), t),
      HomeRangePreset.thisMonth => (DateTime(t.year, t.month), t),
      HomeRangePreset.lastMonth => (
        DateTime(t.year, t.month - 1),
        DateTime(t.year, t.month, 0),
      ),
    };
  }
}

/// An inclusive run of local calendar days shown on the Home tab, at most
/// [maxDays] long and never past today.
@immutable
class HomeRange {
  HomeRange._(DateTime start, DateTime end, this.preset)
    : start = DateUtils.dateOnly(start),
      end = DateUtils.dateOnly(end);

  /// The range [preset] covers on [today] (now by default).
  factory HomeRange.preset(HomeRangePreset preset, {DateTime? today}) {
    final (s, e) = preset.resolve(today ?? DateTime.now());
    return HomeRange._(s, e, preset);
  }

  /// A picked range: days in either order, clamped to today and to
  /// [maxDays]. Becomes the matching preset when it is one, so the preset
  /// stays highlighted and keeps up with the date.
  factory HomeRange.custom(DateTime a, DateTime b, {DateTime? today}) {
    final t = DateUtils.dateOnly(today ?? DateTime.now());
    var s = DateUtils.dateOnly(a.isBefore(b) ? a : b);
    var e = DateUtils.dateOnly(a.isBefore(b) ? b : a);
    if (e.isAfter(t)) e = t;
    if (s.isAfter(e)) s = e;
    if (daysBetween(s, e) + 1 > maxDays) {
      s = DateUtils.addDaysToDate(e, -(maxDays - 1));
    }
    for (final p in HomeRangePreset.values) {
      final (ps, pe) = p.resolve(t);
      if (ps == s && pe == e) return HomeRange._(s, e, p);
    }
    return HomeRange._(s, e, null);
  }

  /// Longest range: a quarter, so loading it stays a handful of pages for
  /// most apps.
  static const int maxDays = 92;

  final DateTime start;
  final DateTime end;

  /// Set when this range follows a preset (and moves with the date).
  final HomeRangePreset? preset;

  String get startKey => isoLocalDayKey(start);
  String get endKey => isoLocalDayKey(end);

  int get dayCount => daysBetween(start, end) + 1;

  /// Day keys, newest first.
  List<String> get dayKeysNewestFirst => [
    for (var i = 0; i < dayCount; i++)
      isoLocalDayKey(DateUtils.addDaysToDate(end, -i)),
  ];

  bool containsKey(String dayKey) =>
      dayKey.compareTo(startKey) >= 0 && dayKey.compareTo(endKey) <= 0;

  /// The same preset on [today]; a custom range doesn't move.
  HomeRange resolvedOn(DateTime today) {
    final p = preset;
    return p == null ? this : HomeRange.preset(p, today: today);
  }

  /// The [dayCount] days right before this range, for "vs previous period".
  HomeRange get previousPeriod {
    final e = DateUtils.addDaysToDate(start, -1);
    return HomeRange._(DateUtils.addDaysToDate(e, -(dayCount - 1)), e, null);
  }

  /// Covers one calendar month from its 1st (through its last day, or
  /// through today for the current month).
  bool _isMonthAligned(DateTime today) {
    if (start.day != 1) return false;
    final monthEnd = DateTime(start.year, start.month + 1, 0);
    if (end == monthEnd) return true;
    final t = DateUtils.dateOnly(today);
    return end == t && t.year == start.year && t.month == start.month;
  }

  /// The previous ([direction] < 0) or next period of the same kind:
  /// calendar months step by month, anything else by its length. Never
  /// past today; null when there is nothing newer.
  HomeRange? shifted(int direction, {DateTime? today}) {
    final t = DateUtils.dateOnly(today ?? DateTime.now());
    if (direction > 0 && !end.isBefore(t)) return null;
    if (_isMonthAligned(t)) {
      final s = DateTime(start.year, start.month + direction.sign);
      final e = DateTime(s.year, s.month + 1, 0);
      return HomeRange.custom(s, e.isAfter(t) ? t : e, today: t);
    }
    final step = dayCount * direction.sign;
    var s = DateUtils.addDaysToDate(start, step);
    var e = DateUtils.addDaysToDate(end, step);
    if (e.isAfter(t)) {
      e = t;
      s = DateUtils.addDaysToDate(t, -(dayCount - 1));
    }
    return HomeRange.custom(s, e, today: t);
  }

  /// Short header title (it shares a phone's width with the header
  /// buttons; the dates go underneath): a month's name for a calendar
  /// month, otherwise the number of days, e.g. `7 days`.
  String title({DateTime? today}) {
    final t = DateUtils.dateOnly(today ?? DateTime.now());
    if (_isMonthAligned(t)) {
      return (start.year == t.year ? DateFormat.MMMM() : DateFormat.yMMM())
          .format(start);
    }
    return 'transactions.range.dayCount'.plural(dayCount);
  }

  /// The dates themselves, e.g. `Dec 5 – 11` or `Nov 28 – Dec 4, 2025`.
  String dates({DateTime? today, bool withYear = false}) {
    final thisYear = (today ?? DateTime.now()).year;
    final showYear = withYear || start.year != thisYear || end.year != thisYear;
    if (start == end) {
      return (showYear ? DateFormat.yMMMd() : DateFormat.MMMd()).format(start);
    }
    if (start.year != end.year) {
      return '${DateFormat.yMMMd().format(start)} – '
          '${DateFormat.yMMMd().format(end)}';
    }
    final left = DateFormat.MMMd().format(start);
    final right = start.month == end.month
        ? DateFormat.d().format(end)
        : DateFormat.MMMd().format(end);
    return showYear ? '$left – $right, ${end.year}' : '$left – $right';
  }

  @override
  bool operator ==(Object other) =>
      other is HomeRange &&
      other.start == start &&
      other.end == end &&
      other.preset == preset;

  @override
  int get hashCode => Object.hash(start, end, preset);

  @override
  String toString() => 'HomeRange($startKey..$endKey, ${preset?.name})';
}

/// Whole local calendar days from [a] to [b] (DST-safe).
int daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
