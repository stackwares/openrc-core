import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openrc/core/animations/app_motion.dart';
import 'package:openrc/core/extensions/context_extensions.dart';
import 'package:openrc/features/transactions/home_range.dart';
import 'package:openrc/features/transactions/widgets/jump_to_day_sheet.dart';
import 'package:openrc/theme/app_tokens.dart';
import 'package:openrc/widgets/adaptive_modal.dart';
import 'package:openrc/widgets/app_segmented_control.dart';
import 'package:openrc/widgets/range_calendar.dart';

/// What the Home tab should show: one day, or a run of days.
sealed class HomePeriodPick {
  const HomePeriodPick();
}

final class HomeDayPick extends HomePeriodPick {
  const HomeDayPick(this.day);
  final DateTime day;
}

final class HomeRangePick extends HomePeriodPick {
  const HomeRangePick(this.range);
  final HomeRange range;
}

enum _PeriodMode { day, range }

/// Picks the Home tab's period. `Day` is the familiar quick picks and
/// calendar (a tap opens the day); `Range` has one-tap presets and a range
/// calendar with an apply button. Opens on the tab that matches what's shown.
Future<HomePeriodPick?> showHomePeriodSheet(
  BuildContext context, {
  required DateTime selectedDay,
  HomeRange? range,
  DateTime? lastDay,
}) {
  return showAdaptiveSheet<HomePeriodPick>(
    context: context,
    dialogMaxWidth: 440,
    dialogMaxHeight: 760,
    builder: (_) => _HomePeriodSheet(
      selectedDay: selectedDay,
      range: range,
      lastDay: lastDay,
    ),
  );
}

class _HomePeriodSheet extends StatefulWidget {
  const _HomePeriodSheet({
    required this.selectedDay,
    required this.range,
    required this.lastDay,
  });

  final DateTime selectedDay;
  final HomeRange? range;
  final DateTime? lastDay;

  @override
  State<_HomePeriodSheet> createState() => _HomePeriodSheetState();
}

class _HomePeriodSheetState extends State<_HomePeriodSheet> {
  late _PeriodMode _mode = widget.range == null
      ? _PeriodMode.day
      : _PeriodMode.range;

  @override
  Widget build(BuildContext context) {
    final tt = context.textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            0,
            AppSpace.lg,
            AppSpace.sm,
          ),
          child: Text(
            'transactions.range.sheetTitle'.tr(),
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            0,
            AppSpace.gutter,
            AppSpace.sm,
          ),
          child: AppSegmentedControl<_PeriodMode>(
            values: _PeriodMode.values,
            labels: {
              _PeriodMode.day: 'transactions.range.modeDay'.tr(),
              _PeriodMode.range: 'transactions.range.modeRange'.tr(),
            },
            groupValue: _mode,
            onValueChanged: (m) {
              if (m != null) setState(() => _mode = m);
            },
          ),
        ),
        Flexible(
          child: AnimatedSize(
            duration: AppMotion.of(context, AppMotion.fast),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: switch (_mode) {
              _PeriodMode.day => JumpToDayPanel(
                key: const ValueKey('day'),
                selectedDay: widget.selectedDay,
                lastDay: widget.lastDay,
                showTitle: false,
                highlightSelected: widget.range == null,
                onPicked: (day) => Navigator.of(context).pop(HomeDayPick(day)),
              ),
              _PeriodMode.range => _RangePanel(
                key: const ValueKey('range'),
                range: widget.range,
              ),
            },
          ),
        ),
      ],
    );
  }
}

class _RangePanel extends StatefulWidget {
  const _RangePanel({super.key, required this.range});

  final HomeRange? range;

  @override
  State<_RangePanel> createState() => _RangePanelState();
}

class _RangePanelState extends State<_RangePanel> {
  late DateTime? _start = widget.range?.start;
  late DateTime? _end = widget.range?.end;

  void _apply() {
    final s = _start;
    final e = _end;
    if (s == null || e == null) return;
    Navigator.of(
      context,
    ).pop(s == e ? HomeDayPick(s) : HomeRangePick(HomeRange.custom(s, e)));
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.textTheme;
    final scheme = context.colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final s = _start;
    final e = _end;
    final days = s != null && e != null ? daysBetween(s, e) + 1 : null;
    final hint = s == null
        ? 'transactions.range.hintStart'.tr()
        : e == null
        ? 'transactions.range.hintEnd'.tr(
            namedArgs: {'max': '${HomeRange.maxDays}'},
          )
        : 'transactions.range.dayCount'.plural(days!);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
            child: Wrap(
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                for (final p in HomeRangePreset.values)
                  ChoiceChip(
                    label: Text(p.label, style: tt.labelLarge),
                    selected: widget.range?.preset == p,
                    showCheckmark: false,
                    onSelected: (_) => Navigator.of(
                      context,
                    ).pop(HomeRangePick(HomeRange.preset(p))),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          const Divider(indent: AppSpace.gutter, endIndent: AppSpace.gutter),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.gutter,
              AppSpace.xs,
              AppSpace.gutter,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _DateField(
                    label: 'transactions.range.start'.tr(),
                    day: s,
                    active: s == null || e != null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: _DateField(
                    label: 'transactions.range.end'.tr(),
                    day: e,
                    active: s != null && e == null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          RangeCalendar(
            start: s,
            end: e,
            firstDate: DateTime(2010),
            lastDate: today,
            today: today,
            maxDays: HomeRange.maxDays,
            onChanged: (start, end) => setState(() {
              _start = start;
              _end = end;
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.gutter,
              AppSpace.xs,
              AppSpace.gutter,
              AppSpace.sm,
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fast),
              child: Text(
                hint,
                key: ValueKey(hint),
                textAlign: TextAlign.center,
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: days == null ? null : _apply,
              child: Text(
                days == null
                    ? 'transactions.range.apply'.tr()
                    : days == 1
                    ? 'transactions.range.showDay'.tr()
                    : 'transactions.range.showDays'.tr(
                        namedArgs: {'count': '$days'},
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One end of the pending range; [active] is the end the next tap sets.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.day,
    required this.active,
  });

  final String label;
  final DateTime? day;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final tt = context.textTheme;
    final d = day;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.row),
        border: Border.all(
          color: active ? scheme.primary : context.appColors.hairline,
          width: active ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: tt.labelSmall?.copyWith(
              color: active ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            d == null
                ? 'transactions.range.pickDay'.tr()
                : DateFormat.yMMMd().format(d),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: d == null ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
