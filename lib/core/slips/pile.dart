import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/glide.dart';
import '../motion/motion.dart';
import '../ui/rows.dart';

/// Slips lying on top of each other, in the order given, the most urgent first.
/// Only the coloured edges of the lower ones show, so you can tell what is
/// waiting. A tap spreads them out.
class SlipPile extends StatefulWidget {
  const SlipPile({super.key, required this.title, required this.slips, this.top = 28});
  final String title;

  /// Compact slips. Give each a key, so that it can glide to its new place when
  /// the list changes.
  final List<Widget> slips;

  /// Space above the heading.
  final double top;

  @override
  State<SlipPile> createState() => _SlipPileState();
}

class _SlipPileState extends State<SlipPile> with SingleTickerProviderStateMixin {
  bool _open = false;
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
    reverseDuration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _toggle() {
    Buzz.tap(context);
    setState(() => _open = !_open);
    if (context.calm) {
      _c.value = _open ? 1 : 0;
    } else {
      _open ? _c.forward() : _c.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.slips.length;
    if (n == 0) return const SizedBox.shrink();
    final piled = n > 1 && !_open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          widget.title,
          top: widget.top,
          action: n < 2 ? null : (_open ? 'Stack them' : 'Spread out all $n'),
          onAction: _toggle,
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: piled ? _toggle : null,
          child: Semantics(
            container: true,
            button: piled,
            label: piled ? '$n slips. Tap to spread them out' : null,
            onTap: piled ? _toggle : null,
            excludeSemantics: piled,
            child: ExcludeFocus(
              excluding: piled,
              child: IgnorePointer(
                ignoring: piled,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => _PileLayout(
                    t: n == 1 ? 1 : _c.value,
                    back: _c.status == AnimationStatus.reverse,
                    children: [
                      for (final slip in widget.slips)
                        Glide(key: slip.key == null ? null : ValueKey(slip.key), child: slip),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PileLayout extends MultiChildRenderObjectWidget {
  const _PileLayout({required this.t, required this.back, required super.children});
  final double t;
  final bool back;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPile(t, back);

  @override
  void updateRenderObject(BuildContext context, _RenderPile render) => render.update(t, back);
}

class _PileData extends ContainerBoxParentData<RenderBox> {
  double open = 0;
}

class _RenderPile extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PileData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PileData> {
  _RenderPile(this._t, this._back);
  double _t;
  bool _back;

  /// How much of each lower slip shows, in pixels, and how many of them do.
  static const _peek = 10.0;
  static const _shown = 3;

  /// The space between two slips once they are spread out.
  static const _gap = 12.0;

  void update(double t, bool back) {
    if (t == _t && back == _back) return;
    _t = t;
    _back = back;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PileData) child.parentData = _PileData();
  }

  /// How far slip [i] has moved from the pile, at 0, to its own place, at 1. The
  /// slips leave one after another, and settle with a little bounce.
  double _at(int i) {
    final wait = math.min(i, 5) * .07;
    final x = ((_t - wait) / (1 - wait)).clamp(0.0, 1.0);
    return _back ? Curves.easeInOutCubic.transform(x) : Moves.spring.transform(x);
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final each = BoxConstraints.tightFor(width: width);
    var child = firstChild;
    var i = 0;
    var spread = 0.0, first = 0.0, bottom = 0.0;
    while (child != null) {
      child.layout(each, parentUsesSize: true);
      final h = child.size.height;
      if (i == 0) first = h;
      final data = child.parentData! as _PileData;
      final piled = first + math.min(i, _shown) * _peek - h;
      data
        ..open = _at(i)
        ..offset = Offset(0, i == 0 ? 0 : lerpDouble(piled, spread, data.open)!);
      bottom = math.max(bottom, data.offset.dy + h);
      spread += h + _gap;
      child = data.nextSibling;
      i++;
    }
    size = constraints.constrain(Size(width, bottom));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Back to front, so the first slip lies on top.
    var child = lastChild;
    var i = childCount - 1;
    while (child != null) {
      final data = child.parentData! as _PileData;
      final k = data.open;
      final shut = 1 - k.clamp(0.0, 1.0);
      if (k > .01 || i <= _shown) {
        final body = child;
        final at = data.offset;
        final centre = Offset(size.width / 2, at.dy + body.size.height);
        final m = Matrix4.identity()
          ..translateByDouble(centre.dx, centre.dy, 0, 1)
          ..rotateZ((i.isOdd ? .012 : -.009) * (i == 0 ? 0 : shut))
          ..scaleByDouble(1 - math.min(i, _shown) * .026 * shut, 1, 1, 1)
          ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
        void draw(PaintingContext c, Offset o) =>
            c.pushTransform(needsCompositing, o, m, (c, o) => c.paintChild(body, o + at));
        if (i == 0 || shut == 0) {
          draw(context, offset);
        } else {
          // A slip taller than the one on top must not stick out above it.
          final top = lerpDouble(firstChild!.size.height * .5, -40, k.clamp(0.0, 1.0))!;
          context.pushClipRect(
            needsCompositing,
            offset,
            Rect.fromLTRB(-30, top, size.width + 30, size.height + 60),
            draw,
          );
        }
      }
      child = data.previousSibling;
      i--;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _PileData;
      final target = child;
      if (result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (r, p) => target.hitTest(r, position: p),
      )) {
        return true;
      }
      child = data.nextSibling;
    }
    return false;
  }

  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicHeight(double width) => 0;
}
