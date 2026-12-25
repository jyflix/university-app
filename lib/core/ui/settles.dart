import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Over the stretch between [from] and [to] the bar of a scrolling page goes
/// from one look to another. A page let go in there finishes that way, so
/// nothing ever rests half faded.
class Settles extends StatefulWidget {
  const Settles({super.key, this.from = 0, required this.to, required this.child});
  final double from;
  final double to;
  final Widget child;

  @override
  State<Settles> createState() => _SettlesState();
}

class _SettlesState extends State<Settles> {
  /// A finger moved the page, nothing else.
  bool _byHand = false;

  bool _heard(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _byHand = n.dragDetails != null;
    if (n is ScrollEndNotification && _byHand && !context.calm) {
      _byHand = false;
      final at = n.metrics.pixels, from = widget.from, to = math.min(widget.to, n.metrics.maxScrollExtent);
      final page = n.context == null ? null : Scrollable.maybeOf(n.context!)?.position;
      if (page == null || at <= from + .5 || at >= to - .5) return false;
      scheduleMicrotask(() {
        if (mounted && !page.isScrollingNotifier.value) unawaited(page.animateTo(at < (from + to) / 2 ? from : to, duration: const Duration(milliseconds: 240), curve: Moves.ease));
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(onNotification: _heard, child: widget.child);
}
