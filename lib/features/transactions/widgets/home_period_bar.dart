import 'package:flutter/material.dart';
import 'package:openrc/core/animations/app_motion.dart';
import 'package:openrc/core/extensions/context_extensions.dart';
import 'package:openrc/widgets/pressable_scale.dart';

/// One quick pick in [HomePeriodBar].
class HomePeriodOption {
  const HomePeriodOption({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  /// Stable key, so the bar can scroll the selected pick into view.
  final String id;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
}

/// The Home tab's second header row on phones: previous and next at the
/// edges, quick picks (days, presets, more dates) scrolling between them.
/// It gives the title the whole first row and puts the period, the tab's
/// main control, one tap away.
class HomePeriodBar extends StatefulWidget implements PreferredSizeWidget {
  const HomePeriodBar({
    super.key,
    required this.options,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.onPrevious,
    required this.onNext,
  });

  final List<HomePeriodOption> options;
  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  static const double height = 48;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  State<HomePeriodBar> createState() => _HomePeriodBarState();
}

class _HomePeriodBarState extends State<HomePeriodBar> {
  final _keys = <String, GlobalKey>{};

  String? get _selectedId =>
      widget.options.where((o) => o.selected).firstOrNull?.id;

  @override
  void initState() {
    super.initState();
    _revealSelected(animate: false);
  }

  @override
  void didUpdateWidget(HomePeriodBar old) {
    super.didUpdateWidget(old);
    final before = old.options.where((o) => o.selected).firstOrNull?.id;
    if (before != _selectedId) _revealSelected(animate: true);
  }

  /// Scrolls the selected pick into view (e.g. after the arrows land on a
  /// preset further along the row).
  void _revealSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final id = _selectedId;
      final ctx = id == null ? null : _keys[id]?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: animate
            ? AppMotion.of(context, AppMotion.fast)
            : Duration.zero,
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final fade = scheme.surface;
    return SizedBox(
      height: HomePeriodBar.height,
      child: Row(
        children: [
          const SizedBox(width: 13),
          _StepButton(
            icon: Icons.chevron_left_rounded,
            tooltip: widget.previousTooltip,
            onPressed: widget.onPrevious,
          ),
          Expanded(
            // Soft edges show the row scrolls under the arrows.
            child: ShaderMask(
              shaderCallback: (rect) => LinearGradient(
                colors: [
                  fade.withValues(alpha: 0),
                  fade,
                  fade,
                  fade.withValues(alpha: 0),
                ],
                stops: const [0, 0.05, 0.95, 1],
              ).createShader(rect),
              blendMode: BlendMode.dstIn,
              // A handful of picks: built at once, so the selected one can
              // always be scrolled to.
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Row(
                  children: [
                    for (final (i, o) in widget.options.indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      _PeriodChip(
                        key: _keys.putIfAbsent(o.id, GlobalKey.new),
                        option: o,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.chevron_right_rounded,
            tooltip: widget.nextTooltip,
            onPressed: widget.onNext,
          ),
          const SizedBox(width: 13),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final fill = dark ? scheme.surfaceContainer : scheme.surfaceContainerLowest;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        fixedSize: const Size(34, 34),
        minimumSize: const Size(34, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        backgroundColor: fill,
        disabledBackgroundColor: fill.withValues(alpha: 0.5),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: context.appColors.hairline),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({super.key, required this.option});

  final HomePeriodOption option;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final selected = option.selected;
    final fg = selected ? scheme.primary : scheme.onSurface;
    final icon = option.icon;
    return Semantics(
      button: true,
      selected: selected,
      child: PressableScale(
        enabled: option.onTap != null,
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          curve: Curves.easeOut,
          decoration: ShapeDecoration(
            color: selected
                ? Color.alphaBlend(
                    scheme.primary.withValues(alpha: 0.16),
                    scheme.surfaceContainerLow,
                  )
                : scheme.surfaceContainerLow,
            shape: StadiumBorder(
              side: BorderSide(
                color: selected
                    ? scheme.primary.withValues(alpha: 0.5)
                    : context.appColors.hairline,
              ),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: option.onTap,
              customBorder: const StadiumBorder(),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: icon != null && option.label.isEmpty ? 10 : 13,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null)
                      Icon(
                        icon,
                        size: 16,
                        color: selected
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    if (icon != null && option.label.isNotEmpty)
                      const SizedBox(width: 6),
                    if (option.label.isNotEmpty)
                      Text(
                        option.label,
                        style: context.textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
