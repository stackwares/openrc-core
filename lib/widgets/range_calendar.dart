import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:openrc/core/animations/app_motion.dart';
import 'package:openrc/core/extensions/context_extensions.dart';

/// A month calendar for picking a run of days in place: the first tap sets
/// the start, the second the end (a tap before the start starts over).
/// Swipe or use the arrows to change month.
///
/// While the end is being picked, days that would make the range longer than
/// [maxDays] are disabled, so every range it reports is one the caller takes.
class RangeCalendar extends StatefulWidget {
  const RangeCalendar({
    super.key,
    required this.start,
    required this.end,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.maxDays,
    this.today,
  });

  /// Picked start; null before the first tap.
  final DateTime? start;

  /// Picked end; null while it's being picked.
  final DateTime? end;

  final DateTime firstDate;
  final DateTime lastDate;

  /// Longest range, in days (inclusive); null for no limit.
  final int? maxDays;

  /// Drawn with a ring; now by default.
  final DateTime? today;

  /// The new start and end (null after the first tap of a new range).
  final void Function(DateTime start, DateTime? end) onChanged;

  @override
  State<RangeCalendar> createState() => _RangeCalendarState();
}

class _RangeCalendarState extends State<RangeCalendar> {
  late DateTime _month;

  /// +1 when the last move went forward: the next month slides in from the
  /// end side.
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    final focus = widget.end ?? widget.start ?? widget.lastDate;
    _month = DateTime(focus.year, focus.month);
  }

  DateTime get _firstMonth =>
      DateTime(widget.firstDate.year, widget.firstDate.month);
  DateTime get _lastMonth =>
      DateTime(widget.lastDate.year, widget.lastDate.month);

  bool get _canGoBack => _month.isAfter(_firstMonth);
  bool get _canGoForward => _month.isBefore(_lastMonth);

  void _moveMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isBefore(_firstMonth) || next.isAfter(_lastMonth)) return;
    setState(() {
      _direction = delta.sign;
      _month = next;
    });
  }

  /// Latest day the end can be, while the end is being picked.
  DateTime? get _maxEnd {
    final s = widget.start;
    final max = widget.maxDays;
    if (s == null || widget.end != null || max == null) return null;
    return DateUtils.addDaysToDate(s, max - 1);
  }

  bool _enabled(DateTime day) {
    if (day.isBefore(DateUtils.dateOnly(widget.firstDate))) return false;
    if (day.isAfter(DateUtils.dateOnly(widget.lastDate))) return false;
    final maxEnd = _maxEnd;
    return maxEnd == null || !day.isAfter(maxEnd);
  }

  void _tap(DateTime day) {
    final s = widget.start;
    if (s == null || widget.end != null || day.isBefore(s)) {
      widget.onChanged(day, null);
    } else {
      widget.onChanged(s, day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final tt = context.textTheme;
    final loc = MaterialLocalizations.of(context);
    final firstWeekday = loc.firstDayOfWeekIndex; // 0 = Sunday
    final weekdays = [
      for (var i = 0; i < 7; i++) loc.narrowWeekdays[(firstWeekday + i) % 7],
    ];
    final duration = AppMotion.of(context, AppMotion.fast);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: loc.previousMonthTooltip,
                onPressed: _canGoBack ? () => _moveMonth(-1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: duration,
                  child: Text(
                    DateFormat.yMMMM().format(_month),
                    key: ValueKey(_month),
                    textAlign: TextAlign.center,
                    style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              IconButton(
                tooltip: loc.nextMonthTooltip,
                onPressed: _canGoForward ? () => _moveMonth(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Text(
                    w,
                    textAlign: TextAlign.center,
                    style: tt.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v.abs() < 200) return;
            final rtl = Directionality.of(context) == TextDirection.rtl;
            _moveMonth((v < 0) != rtl ? 1 : -1);
          },
          child: AnimatedSwitcher(
            duration: duration,
            transitionBuilder: (child, animation) {
              final incoming = child.key == ValueKey(_month);
              final dx = 0.12 * _direction * (incoming ? 1 : -1);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: Offset(dx, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: KeyedSubtree(
              key: ValueKey(_month),
              child: _MonthGrid(
                month: _month,
                firstWeekday: firstWeekday,
                start: widget.start,
                end: widget.end,
                today: DateUtils.dateOnly(widget.today ?? DateTime.now()),
                enabled: _enabled,
                onTap: _tap,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.firstWeekday,
    required this.start,
    required this.end,
    required this.today,
    required this.enabled,
    required this.onTap,
  });

  final DateTime month;
  final int firstWeekday;
  final DateTime? start;
  final DateTime? end;
  final DateTime today;
  final bool Function(DateTime day) enabled;
  final ValueChanged<DateTime> onTap;

  static const double _cellHeight = 44;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // DateTime.weekday: Monday = 1 … Sunday = 7; firstWeekday: Sunday = 0.
    final lead =
        (DateTime(month.year, month.month).weekday % 7 - firstWeekday + 7) % 7;
    final cells = lead + daysInMonth;
    // Always six rows, so the sheet doesn't jump between months.
    const rows = 6;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < rows; r++)
            SizedBox(
              height: _cellHeight,
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: () {
                        final i = r * 7 + c - lead;
                        if (i < 0 || r * 7 + c >= cells) {
                          return const SizedBox.shrink();
                        }
                        final day = DateTime(month.year, month.month, i + 1);
                        return _DayCell(
                          day: day,
                          start: start,
                          end: end,
                          isToday: day == today,
                          enabled: enabled(day),
                          onTap: onTap,
                        );
                      }(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.start,
    required this.end,
    required this.isToday,
    required this.enabled,
    required this.onTap,
  });

  final DateTime day;
  final DateTime? start;
  final DateTime? end;
  final bool isToday;
  final bool enabled;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final s = start;
    final e = end;
    final isStart = s != null && day == s;
    final isEnd = e != null && day == e;
    final isEndpoint = isStart || isEnd;
    final inside = s != null && e != null && day.isAfter(s) && day.isBefore(e);
    final hasBand = s != null && e != null && s != e && (inside || isEndpoint);
    final band = scheme.primary.withValues(alpha: 0.14);

    final Color fg;
    if (isEndpoint) {
      fg = scheme.onPrimary;
    } else if (!enabled) {
      fg = scheme.onSurface.withValues(alpha: 0.28);
    } else if (inside) {
      fg = scheme.primary;
    } else {
      fg = scheme.onSurface;
    }

    final label = MaterialLocalizations.of(context).formatFullDate(day);
    return Semantics(
      button: enabled,
      selected: isEndpoint || inside,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onTap(day) : null,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (hasBand)
              Positioned.fill(
                top: 4,
                bottom: 4,
                child: Row(
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: isStart ? Colors.transparent : band,
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: isEnd ? Colors.transparent : band,
                      ),
                    ),
                  ],
                ),
              ),
            AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fast),
              curve: Curves.easeOutCubic,
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isEndpoint ? scheme.primary : Colors.transparent,
                border: isToday && !isEndpoint
                    ? Border.all(color: scheme.primary, width: 1.5)
                    : null,
              ),
              child: Text(
                '${day.day}',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: fg,
                  fontWeight: isEndpoint || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
