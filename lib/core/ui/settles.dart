import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Keeps a scrolling page from stopping while its bar is halfway between two
/// looks. The bar changes between the scroll offsets [from] and [to]. A page
/// that stops in between scrolls on by itself to one of the two.
class Settles extends StatefulWidget {
  const Settles({super.key, this.from = 0, required this.to, required this.child});
  final double from;
  final double to;
  final Widget child;

  @override
  State<Settles> createState() => _SettlesState();
}

class _SettlesState extends State<Settles> {
  /// Whether a finger moved the page. It then settles at the nearer end.
  /// Otherwise it scrolled by itself, for example to show a field above the
  /// keyboard, and always goes on to [Settles.to] to keep that in sight.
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
