import 'dart:io';
import 'dart:math' as math;

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/avatar_providers.dart';
import '../../../providers/theme_providers.dart';
import '../../../skins/premium_skins.dart';
import '../../../styles/header_skins.dart';
import '../../../styles/tokens.dart';
import '../appearance/skin_animation_scope.dart';
import '../widgets/feature_dot.dart';

/// The ledger’s floating navigation bar, also used for a read-only skin trial.
class LedgerTabBar extends ConsumerWidget {
  static const double barHeight = 56;
  static double bottomInset(double safeArea) => math.max(12, safeArea);

  final int currentIndex;
  final Color primaryColor;
  final bool isDark;
  final double bottomPadding;
  final AppLocalizations l10n;
  final bool previewPaidSkin;
  final HeaderSkin? skin;
  final GlobalKey? centerButtonKey;
  final ValueChanged<int>? onTabTap;
  final VoidCallback? onCenterTap;
  final GestureLongPressStartCallback? onCenterLongPressStart;
  final GestureLongPressMoveUpdateCallback? onCenterLongPressMoveUpdate;
  final GestureLongPressEndCallback? onCenterLongPressEnd;
  final VoidCallback? onCenterLongPressCancel;

  const LedgerTabBar({
    super.key,
    required this.currentIndex,
    required this.primaryColor,
    required this.isDark,
    required this.bottomPadding,
    required this.l10n,
    this.previewPaidSkin = false,
    this.skin,
    this.centerButtonKey,
    this.onTabTap,
    this.onCenterTap,
    this.onCenterLongPressStart,
    this.onCenterLongPressMoveUpdate,
    this.onCenterLongPressEnd,
    this.onCenterLongPressCancel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runtime = ref.watch(premiumSkinsProvider);
    final colors = Theme.of(context).colorScheme;
    final cards = BeeCardTheme.of(context);
    final active = previewPaidSkin ||
        (runtime.active && ref.watch(headerSkinsEnabledProvider));
    final avatarPath = ref.watch(avatarPathProvider).asData?.value;
    final mode = ref.watch(navigationBarModeProvider);
    final fallback = mode == NavigationBarMode.tiled
        ? BeeTokens.tabBarBackground(context).withValues(alpha: 1)
        : (isDark ? cards.surface : cards.soft).withValues(alpha: .95);
    final bgColor = active
        ? Color.lerp(colors.surface, colors.primary, isDark ? .13 : .075)!
            .withValues(alpha: .96 + cards.surface.a * .04)
        : fallback;
    final artwork = active ? runtime.navigationArtwork(context) : null;
    final inactiveColor = isDark ? Colors.white70 : Colors.black54;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final inset = bottomInset(bottomPadding);
    final artworkLayers = [
      if (artwork != null)
        Positioned.fill(child: IgnorePointer(child: artwork)),
      if (skin?.tabBarBuilder != null)
        Positioned.fill(
          child: IgnorePointer(
            child: SkinAnimationScope(
              child: skin!.tabBarBuilder!(primaryColor, isDark),
            ),
          ),
        ),
    ];
    final decoration = BoxDecoration(
      color: bgColor,
      border: Border.all(color: cards.divider),
      borderRadius: BorderRadius.circular(barHeight / 2),
      boxShadow: BeeTokens.tabBarShadow,
    );
    final labels = [
      l10n.tabHome,
      l10n.tabInsights,
      l10n.tabAssets,
      l10n.tabMine
    ];

    if (mode == NavigationBarMode.tiled) {
      return _buildTiledBar(
        bgColor: bgColor,
        inset: inset,
        reduceMotion:
            reduceMotion || MediaQuery.accessibleNavigationOf(context),
        inactiveColor: inactiveColor,
        avatarPath: avatarPath,
        artworkLayers: artworkLayers,
        labels: labels,
      );
    }

    final selectedColor = isDark
        ? Color.lerp(primaryColor, colors.onSurface, .65)!
        : primaryColor;
    final highlightColor = isDark
        ? Color.alphaBlend(selectedColor.withValues(alpha: .14), cards.overlay)
        : cards.overlay;

    return SizedBox(
      height: barHeight + inset,
      child: LayoutBuilder(builder: (context, constraints) {
        // Retain 44dp tab hit regions on narrow phones by reducing margins first.
        const innerPadding = 4.0;
        const minimumTabsWidth =
            (3 + _CapsuleTabs.selectedWeight) * 44 + innerPadding * 2;
        final margin =
            ((constraints.maxWidth - barHeight - 10 - minimumTabsWidth) / 2)
                .clamp(8.0, 22.0);
        final gap =
            (constraints.maxWidth - 2 * margin - barHeight - minimumTabsWidth)
                .clamp(6.0, 10.0);
        return Padding(
          padding: EdgeInsets.fromLTRB(margin, 0, margin, inset),
          child: Row(children: [
            Expanded(
              child: DecoratedBox(
                key: const ValueKey('ledger-navigation-capsule'),
                decoration: decoration,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(barHeight / 2),
                  child: RepaintBoundary(
                    child: Stack(fit: StackFit.expand, children: [
                      ...artworkLayers,
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: innerPadding),
                        child: _CapsuleTabs(
                          currentIndex: currentIndex,
                          labels: labels,
                          icons: [
                            for (var i = 0; i < labels.length; i++)
                              _tabIcon(
                                  i, avatarPath, selectedColor, inactiveColor),
                          ],
                          selectedColor: selectedColor,
                          highlightColor: highlightColor,
                          reduceMotion: reduceMotion,
                          onTabTap: onTabTap,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            SizedBox(width: gap),
            _buildRecordButton(decoration, inactiveColor),
          ]),
        );
      }),
    );
  }

  Widget _tabIcon(
      int index, String? avatarPath, Color selectedColor, Color inactiveColor) {
    if (index == 3) {
      return _avatarIcon(avatarPath, selectedColor, inactiveColor);
    }
    const icons = [
      (Icons.receipt_long_outlined, Icons.receipt_long),
      (Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded),
      (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet),
    ];
    final selected = index == currentIndex;
    return Icon(selected ? icons[index].$2 : icons[index].$1,
        color: selected ? selectedColor : inactiveColor, size: 22);
  }

  Widget _buildTiledBar({
    required Color bgColor,
    required double inset,
    required bool reduceMotion,
    required Color inactiveColor,
    required String? avatarPath,
    required List<Widget> artworkLayers,
    required List<String> labels,
  }) {
    Widget itemContents(Widget icon, String label, {bool selected = false}) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 10,
                color: selected ? primaryColor : inactiveColor,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      );
    }

    Widget tab(int index) => Expanded(
          child: Semantics(
            button: true,
            selected: index == currentIndex,
            child: GestureDetector(
              key: ValueKey('ledger-tab-$index'),
              behavior: HitTestBehavior.opaque,
              onTap: onTabTap == null ? null : () => onTabTap!(index),
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: l10n.localeName == 'ru' ? 4 : 18, vertical: 6),
                child: itemContents(
                  _tabIcon(index, avatarPath, primaryColor, inactiveColor),
                  labels[index],
                  selected: index == currentIndex,
                ),
              ),
            ),
          ),
        );

    const radius = BorderRadius.all(Radius.circular(barHeight / 2));
    return SizedBox(
      height: barHeight + inset,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, inset),
        child: DecoratedBox(
          key: const ValueKey('ledger-navigation-tiled'),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: radius,
            boxShadow: BeeTokens.tabBarShadow,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: RepaintBoundary(
              child: Stack(fit: StackFit.expand, children: [
                ...artworkLayers,
                IgnorePointer(
                  child: Row(children: [
                    _TabHighlight(
                      selected: currentIndex < 2,
                      second: currentIndex == 1,
                      color: primaryColor,
                      reduceMotion: reduceMotion,
                    ),
                    const Spacer(),
                    _TabHighlight(
                      selected: currentIndex >= 2,
                      second: currentIndex == 3,
                      color: primaryColor,
                      reduceMotion: reduceMotion,
                    ),
                  ]),
                ),
                Row(children: [
                  tab(0),
                  tab(1),
                  Expanded(
                    child: _recordGesture(
                      itemContents(
                        Icon(Icons.add_circle_outline,
                            size: 22, color: inactiveColor),
                        l10n.tabRecord,
                      ),
                      showLabel: true,
                    ),
                  ),
                  tab(2),
                  tab(3),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecordButton(BoxDecoration decoration, Color color) {
    return _recordGesture(SizedBox.square(
      dimension: barHeight,
      child: DecoratedBox(
        decoration: decoration,
        child: Center(
            child: Icon(Icons.add_circle_outline, color: color, size: 22)),
      ),
    ));
  }

  Widget _recordGesture(Widget child, {bool showLabel = false}) {
    return Semantics(
      key: const ValueKey('ledger-record'),
      label: l10n.tabRecord,
      button: true,
      child: GestureDetector(
        key: centerButtonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onCenterTap,
        onLongPressStart: onCenterLongPressStart,
        onLongPressMoveUpdate: onCenterLongPressMoveUpdate,
        onLongPressEnd: onCenterLongPressEnd,
        onLongPressCancel: onCenterLongPressCancel,
        child: showLabel ? ExcludeSemantics(child: child) : child,
      ),
    );
  }

  Widget _avatarIcon(
      String? avatarPath, Color selectedColor, Color inactiveColor) {
    final selected = currentIndex == 3;
    final icon = avatarPath != null
        ? Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: selectedColor, width: 1.5)
                  : null,
              image: DecorationImage(
                image: FileImage(File(avatarPath)),
                fit: BoxFit.cover,
              ),
            ),
          )
        : Icon(
            selected ? Icons.person_rounded : Icons.person_outline_rounded,
            color: selected ? selectedColor : inactiveColor,
            size: 24,
          );
    return FeatureDot(
      anchor: 'tab_mine',
      offset: const Offset(-2, 0),
      child: icon,
    );
  }
}

typedef _TabMotion = ({
  double expansion,
  double labelOpacity,
  double highlight
});

class _CapsuleTabs extends StatefulWidget {
  const _CapsuleTabs({
    required this.currentIndex,
    required this.labels,
    required this.icons,
    required this.selectedColor,
    required this.highlightColor,
    required this.reduceMotion,
    this.onTabTap,
  });

  static const selectedWeight = 1.75;

  final int currentIndex;
  final List<String> labels;
  final List<Widget> icons;
  final Color selectedColor;
  final Color highlightColor;
  final bool reduceMotion;
  final ValueChanged<int>? onTabTap;

  @override
  State<_CapsuleTabs> createState() => _CapsuleTabsState();
}

class _CapsuleTabsState extends State<_CapsuleTabs>
    with SingleTickerProviderStateMixin {
  static const _layoutMs = 220;
  static const _labelMs = 160;
  static const _highlightMs = 240;

  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _highlightMs),
    value: 1,
  );
  late List<_TabMotion> _start = _valuesAt(widget.currentIndex);

  @override
  void didUpdateWidget(covariant _CapsuleTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.currentIndex != widget.currentIndex;
    if (widget.reduceMotion) {
      _motion.value = 1;
    } else if (changed) {
      _start = _valuesAt(oldWidget.currentIndex);
      _motion.forward(from: 0);
    }
  }

  List<_TabMotion> _valuesAt(int selectedIndex) {
    // Every entry starts from its displayed value when a new selection arrives.
    // Sharing the width progress keeps the sum of the four weights constant.
    double phase(int durationMs) => Curves.ease
        .transform((_motion.value * _highlightMs / durationMs).clamp(0.0, 1.0));

    final layout = phase(_layoutMs);
    final label = phase(_labelMs);
    final highlight = phase(_highlightMs);
    return List.generate(widget.labels.length, (i) {
      final target = i == selectedIndex ? 1.0 : 0.0;
      if (_motion.isCompleted) {
        return (expansion: target, labelOpacity: target, highlight: target);
      }
      final from = _start[i];
      return (
        expansion: from.expansion + (target - from.expansion) * layout,
        labelOpacity: from.labelOpacity + (target - from.labelOpacity) * label,
        highlight: from.highlight + (target - from.highlight) * highlight,
      );
    });
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, bounds) {
      const extraWeight = _CapsuleTabs.selectedWeight - 1;
      final unitWidth = bounds.maxWidth / (widget.labels.length + extraWeight);
      return AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final values = _valuesAt(widget.currentIndex);
          return Row(children: [
            for (var i = 0; i < widget.labels.length; i++)
              SizedBox(
                width: unitWidth * (1 + extraWeight * values[i].expansion),
                height: LedgerTabBar.barHeight,
                child: _CapsuleTabPress(
                  index: i,
                  label: widget.labels[i],
                  selected: i == widget.currentIndex,
                  reduceMotion: widget.reduceMotion,
                  onTap: widget.onTabTap == null
                      ? null
                      : () => widget.onTabTap!(i),
                  child: _tabContent(i, unitWidth, values[i]),
                ),
              ),
          ]);
        },
      );
    });
  }

  Widget _tabContent(int index, double unitWidth, _TabMotion motion) {
    const horizontalPadding = 3.0;
    final iconWidth = index == 3 ? 24.0 : 22.0;
    final labelWidth = math.max(
        0.0,
        unitWidth * _CapsuleTabs.selectedWeight -
            2 * horizontalPadding -
            iconWidth);
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: horizontalPadding, vertical: 5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.highlightColor.withValues(alpha: motion.highlight),
          borderRadius: BorderRadius.circular(LedgerTabBar.barHeight / 2 - 5),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              widget.icons[index],
              ClipRect(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: motion.expansion,
                  heightFactor: 1,
                  child: Opacity(
                    opacity: motion.labelOpacity,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: labelWidth),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 7),
                        child: Text(
                          widget.labels[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 12,
                            color: widget.selectedColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapsuleTabPress extends StatefulWidget {
  const _CapsuleTabPress({
    required this.index,
    required this.label,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
    required this.child,
  });

  final int index;
  final String label;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_CapsuleTabPress> createState() => _CapsuleTabPressState();
}

class _CapsuleTabPressState extends State<_CapsuleTabPress> {
  static const _pressCurve = Cubic(.2, .75, .25, 1);
  int? _pressedPointer;

  void _press(PointerDownEvent event) {
    if (_pressedPointer != null || event.buttons != kPrimaryButton) return;
    setState(() => _pressedPointer = event.pointer);
  }

  void _release() {
    if (_pressedPointer == null) return;
    setState(() => _pressedPointer = null);
  }

  void _pointerEnded(PointerEvent event) {
    if (event.pointer == _pressedPointer) _release();
  }

  @override
  Widget build(BuildContext context) {
    final animate = !widget.reduceMotion && widget.onTap != null;
    final pressed = animate && _pressedPointer != null;
    return Semantics(
      label: widget.label,
      button: true,
      selected: widget.selected,
      child: GestureDetector(
        key: ValueKey('ledger-tab-${widget.index}'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapCancel: animate ? _release : null,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: animate ? _press : null,
          onPointerUp: _pointerEnded,
          onPointerCancel: _pointerEnded,
          child: ExcludeSemantics(
            child: AnimatedScale(
              scale: pressed ? .955 : 1,
              duration: animate
                  ? Duration(milliseconds: pressed ? 75 : 145)
                  : Duration.zero,
              curve: _pressCurve,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Each pair keeps its highlight on its side of the quick-add button.
class _TabHighlight extends StatefulWidget {
  const _TabHighlight({
    required this.selected,
    required this.second,
    required this.color,
    required this.reduceMotion,
  });

  final bool selected;
  final bool second;
  final Color color;
  final bool reduceMotion;

  @override
  State<_TabHighlight> createState() => _TabHighlightState();
}

class _TabHighlightState extends State<_TabHighlight> {
  late bool _second = widget.second;
  bool _slideWithinPair = false;

  @override
  void didUpdateWidget(covariant _TabHighlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    _slideWithinPair = oldWidget.selected && widget.selected;
    if (widget.selected) _second = widget.second;
  }

  @override
  Widget build(BuildContext context) {
    // A freshly selected pair fades in directly at the selected tab.
    final fade =
        widget.reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    final slide = widget.reduceMotion || !_slideWithinPair
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return Expanded(
      flex: 2,
      child: AnimatedOpacity(
        opacity: widget.selected ? 1 : 0,
        duration: fade,
        curve: Curves.easeOutCubic,
        child: AnimatedAlign(
          alignment: _second
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          duration: slide,
          curve: Curves.easeOutCubic,
          child: FractionallySizedBox(
            widthFactor: .5,
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
