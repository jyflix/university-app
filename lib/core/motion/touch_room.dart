import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks a control that a finger should be able to hit. [Press] is one, so
/// there is rarely a reason to use it directly.
///
/// Controls keep the size that looks right. Under a [TouchHost] a touch just
/// beside a small one counts as a touch on it, as long as it is not on
/// something else that can be pressed.
class TouchRoom extends SingleChildRenderObjectWidget {
  const TouchRoom({super.key, required super.child});

  /// The smallest width and height a finger can hit with ease, in pixels.
  static const least = 48.0;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchRoom();
}

class _RenderTouchRoom extends RenderProxyBox {
  static final _all = <_RenderTouchRoom>{};

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _all.add(this);
  }

  @override
  void detach() {
    _all.remove(this);
    super.detach();
  }

  Rect _around(Rect r) => Rect.fromCenter(
    center: r.center,
    width: math.max(TouchRoom.least, r.width),
    height: math.max(TouchRoom.least, r.height),
  );

  Rect _in(RenderObject? ancestor) =>
      MatrixUtils.transformRect(getTransformTo(ancestor), Offset.zero & size);

  bool get _small =>
      hasSize && !size.isEmpty && (size.width < TouchRoom.least || size.height < TouchRoom.least);

  /// The area a screen reader shows for the control: widened to
  /// [TouchRoom.least], unless another control is in the way.
  @override
  Rect get semanticBounds {
    final own = Offset.zero & size;
    if (!_small) return own;
    final to = Matrix4.tryInvert(getTransformTo(null));
    if (to == null) return own;
    final wide = _around(own);
    for (final other in _all) {
      if (other == this || !other.hasSize) continue;
      final r = MatrixUtils.transformRect(to, other._in(null));
      // A control that this one lies on, or that lies on this one, does not count.
      if (r.overlaps(wide) && !r.overlaps(own)) return own;
    }
    return wide;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }
}

/// Forgives a finger that lands just beside a small control. One of these goes
/// around the whole app.
class TouchHost extends SingleChildRenderObjectWidget {
  const TouchHost({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTouchHost();
}

class _RenderTouchHost extends RenderProxyBox {
  bool _hits(Offset at, [_RenderTouchRoom? wanted]) {
    final result = BoxHitTestResult();
    super.hitTest(result, position: at);
    return result.path.any(
      (e) => e.target is _RenderTouchRoom && (wanted == null || e.target == wanted),
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_hits(position)) return super.hitTest(result, position: position);
    final near = <(double, Offset, _RenderTouchRoom)>[];
    for (final r in _RenderTouchRoom._all) {
      if (!r._small) continue;
      final own = r._in(this);
      if (own.isEmpty || !own.isFinite || !r._around(own).contains(position)) continue;
      final inside = own.deflate(math.min(1, own.shortestSide / 4));
      final at = Offset(
        position.dx.clamp(inside.left, inside.right),
        position.dy.clamp(inside.top, inside.bottom),
      );
      near.add(((at - position).distanceSquared, at, r));
    }
    near.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, at, r) in near) {
      // The control may be on a covered page or under a sheet. Then it is not hit.
      if (_hits(at, r)) return super.hitTest(result, position: at);
    }
    return super.hitTest(result, position: position);
  }
}
