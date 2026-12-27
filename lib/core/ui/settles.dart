import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Over the stretch between [from] and [to] the bar of a scrolling page goes
/// from one look to another. A page that stops in there finishes that way, so
/// nothing ever rests between the two.
class Settles extends StatefulWidget {
  const Settles({super.key, this.from = 0, required this.to, required this.child});
  final double from;
  final double to;
  final Widget child;

  @override
  State<Settles> createState() => _SettlesState();
}

class _SettlesState extends State<Settles> {
  /// A finger moved the page. Otherwise it moved by itself, to show a field
  /// above the keyboard for one. What it wanted to show stays in sight only if
  /// it goes on the same way.
  bool _byHand = false;

  bool _heard(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _byHand = n.dragDetails != null;
    if (n is ScrollEndNotification && !context.calm) {
      final at = n.metrics.pixels,
          from = widget.from,
          to = math.min(widget.to, n.metrics.maxScrollExtent),
          back = _byHand && at < (from + to) / 2;
      _byHand = false;
      final page = n.context == null ? null : Scrollable.maybeOf(n.context!)?.position;
      if (page == null || at <= from + .5 || at >= to - .5) return false;
      scheduleMicrotask(() {
        if (mounted && !page.isScrollingNotifier.value) {
          unawaited(
            page.animateTo(
              back ? from : to,
              duration: const Duration(milliseconds: 240),
              curve: Moves.ease,
            ),
          );
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(onNotification: _heard, child: widget.child);
}
