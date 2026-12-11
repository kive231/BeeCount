import 'package:flutter/material.dart';

/// Keeps each tab mounted so filters and scroll positions survive a switch.
class LedgerTabPages extends StatefulWidget {
  const LedgerTabPages({
    super.key,
    required this.index,
    required this.pages,
  });

  final int index;
  final List<Widget> pages;

  @override
  State<LedgerTabPages> createState() => _LedgerTabPagesState();
}

class _LedgerTabPagesState extends State<LedgerTabPages>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  bool _reduceMotion = false;
  double _startOffset = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (_reduceMotion) _motion.value = 1;
  }

  @override
  void didUpdateWidget(covariant LedgerTabPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index || _reduceMotion) return;
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    _startOffset =
        widget.index > oldWidget.index ? 8.0 * direction : -8.0 * direction;
    _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: _motion,
        child: RepaintBoundary(
          child: IndexedStack(
            index: widget.index,
            children: [
              for (var i = 0; i < widget.pages.length; i++)
                TickerMode(
                  enabled: i == widget.index,
                  child: ExcludeFocus(
                    excluding: i != widget.index,
                    child: widget.pages[i],
                  ),
                ),
            ],
          ),
        ),
        builder: (context, child) {
          final remaining = 1 - Curves.easeOutCubic.transform(_motion.value);
          return Transform.translate(
            offset: Offset(_startOffset * remaining, 0),
            child: Opacity(opacity: 1 - .40 * remaining, child: child),
          );
        },
      ),
    );
  }
}
