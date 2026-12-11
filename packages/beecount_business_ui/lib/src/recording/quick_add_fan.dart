import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../shared/action_menu.dart';

enum BeeQuickAddFanPlacement { centered, bottomRight }

/// Controlled overlay. Geometry is shared with the host's release hit testing;
/// platform permissions and recording actions remain in the App.
class BeeQuickAddFan extends StatelessWidget {
  const BeeQuickAddFan({
    super.key,
    required this.origin,
    required this.actions,
    required this.title,
    required this.hint,
    required this.cancelLabel,
    required this.onSelected,
    required this.onDismiss,
    this.disabled = const {},
    this.hoveredIndex,
    this.progress = 1,
    this.placement = BeeQuickAddFanPlacement.centered,
    this.closeSize = 50,
  });
  final Offset origin;
  final List<BeeAction> actions;
  final String title, hint, cancelLabel;
  final ValueChanged<String> onSelected;
  final VoidCallback onDismiss;
  final Set<String> disabled;
  final int? hoveredIndex;
  final double progress;
  final BeeQuickAddFanPlacement placement;
  final double closeSize;

  static const offsets = [Offset(-97, -56), Offset(0, -112), Offset(97, -56)];
  // A 128dp radius at 12°, 45°, and 78° above the leftward axis.
  static const _bottomRightOffsets = [
    Offset(-125.20, -26.61),
    Offset(-90.51, -90.51),
    Offset(-26.61, -125.20),
  ];
  static const actionRadius = 27.0;

  static Offset centerFor(Offset origin, int index,
      {double progress = 1,
      BeeQuickAddFanPlacement placement = BeeQuickAddFanPlacement.centered}) {
    final positions = placement == BeeQuickAddFanPlacement.bottomRight
        ? _bottomRightOffsets
        : offsets;
    return origin + positions[index] * progress;
  }

  Offset actionCenter(int index, {double progress = 1}) =>
      centerFor(origin, index, placement: placement, progress: progress);

  static Offset safeOrigin(Offset anchor, Size viewport) => Offset(
      anchor.dx.clamp(math.min(129, viewport.width / 2),
          math.max(viewport.width - 129, viewport.width / 2)),
      anchor.dy
          .clamp(math.min(240, viewport.height - 40), viewport.height - 40));

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    if (p == 0) return const SizedBox.shrink();
    final theme = Theme.of(context), cards = BeeCardTheme.of(context);
    final accentInk =
        ThemeData.estimateBrightnessForColor(theme.colorScheme.primary) ==
                Brightness.light
            ? const Color(0xff262829)
            : Colors.white;
    return Material(
        type: MaterialType.transparency,
        child: Stack(children: [
          Positioned.fill(
              child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                  child: ModalBarrier(
                      color: Colors.black.withValues(alpha: .3 * p),
                      dismissible: true,
                      onDismiss: onDismiss,
                      semanticsLabel: cancelLabel))),
          Positioned(
              left: 17,
              right: 17,
              top: math.max(
                  8,
                  origin.dy -
                      (placement == BeeQuickAddFanPlacement.bottomRight
                          ? 244
                          : 199)),
              child: Center(
                  child: Opacity(
                      opacity: p,
                      child: Container(
                          constraints: const BoxConstraints(maxWidth: 320),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                              color: cards.surface,
                              borderRadius: BorderRadius.circular(15)),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(title,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(hint,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 11, color: theme.hintColor)),
                          ]))))),
          for (var i = 0; i < actions.length && i < offsets.length; i++)
            ..._buildAction(context, i, p, accentInk),
          Positioned(
              left: origin.dx - closeSize / 2,
              top: origin.dy - closeSize / 2,
              child: SizedBox.square(
                  dimension: closeSize,
                  child: Material(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(
                          placement == BeeQuickAddFanPlacement.bottomRight
                              ? closeSize / 2
                              : 17),
                      child: BeeIconButton(
                          key: const ValueKey('quick-fan-dismiss'),
                          label: cancelLabel,
                          icon: BeeLineIcon('X', color: accentInk),
                          onPressed: onDismiss)))),
        ]));
  }

  Iterable<Widget> _buildAction(
      BuildContext context, int index, double progress, Color accentInk) sync* {
    final action = actions[index];
    final center = actionCenter(index, progress: progress);
    final isHovered = index == hoveredIndex;
    final isEnabled = !disabled.contains(action.id);
    final isCornerFan = placement == BeeQuickAddFanPlacement.bottomRight;
    final theme = Theme.of(context);
    final surface = BeeCardTheme.of(context).surface;
    final onTap = isEnabled ? () => onSelected(action.id) : null;

    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        action.label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface),
      ),
    );
    final circle = AnimatedScale(
      duration: const Duration(milliseconds: 150),
      scale: isHovered ? 1.12 : 1,
      child: Container(
        width: actionRadius * 2,
        height: actionRadius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isHovered ? theme.colorScheme.primary : surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .1),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: IconTheme(
          data: IconThemeData(
            size: 24,
            color: !isEnabled
                ? theme.disabledColor
                : isHovered
                    ? accentInk
                    : theme.colorScheme.onSurface,
          ),
          child: Center(child: action.icon),
        ),
      ),
    );

    yield Positioned(
      left: center.dx - 32,
      top: center.dy - actionRadius,
      child: Transform.scale(
        scale: progress,
        child: Opacity(
          opacity: progress,
          child: Semantics(
            key: ValueKey('quick-fan-${action.id}'),
            container: true,
            button: true,
            enabled: isEnabled,
            selected: isHovered,
            label: action.label,
            excludeSemantics: true,
            onTap: onTap,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 64,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    circle,
                    if (!isCornerFan) ...[const SizedBox(height: 6), label],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!isCornerFan) return;

    final viewport = MediaQuery.sizeOf(context);
    final outerLabel = Opacity(
      opacity: progress,
      child: ExcludeSemantics(child: InkWell(onTap: onTap, child: label)),
    );
    const labelWidth = 72.0;
    const gap = 6.0;
    switch (index) {
      case 0:
        yield Positioned(
          right: viewport.width - center.dx + actionRadius + gap,
          bottom: viewport.height - center.dy,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: labelWidth),
            child: outerLabel,
          ),
        );
      case 1:
        const diagonalInset = 26.0;
        yield Positioned(
          right: viewport.width - center.dx + diagonalInset,
          bottom: viewport.height - center.dy + diagonalInset,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: labelWidth),
            child: outerLabel,
          ),
        );
      case 2:
        yield Positioned(
          left: center.dx - labelWidth / 2,
          width: labelWidth,
          bottom: viewport.height - center.dy + actionRadius + gap,
          child: Center(child: outerLabel),
        );
    }
  }
}
