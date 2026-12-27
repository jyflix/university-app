import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'ambient.dart';

/// Lets its child sway, bob or pulse with the [Ambient] clock.
///
/// Only the way the child is painted changes. An [AnimatedBuilder] would build
/// on every frame, and inside a [LayoutBuilder] the whole scene around it would
/// be laid out and painted again each time.
class Sway extends StatelessWidget {
  const Sway({
    super.key,
    this.turn,
    this.slide,
    this.scale,
    this.fade,
    this.pivot = Alignment.center,
    this.also,
    required this.child,
  });

  /// How far it is turned around [pivot] at a second of [Ambient], in radians.
  final double Function(double time)? turn;
  final Offset Function(double time)? slide;

  /// Its size, 1 being its own.
  final double Function(double time)? scale;

  /// How much of it shows, 0 to 1.
  final double Function(double time)? fade;
  final Alignment pivot;

  /// Something besides the clock that moves it, such as a drag. The child is
  /// placed anew whenever this notifies.
  final Listenable? also;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _Swayed(this, Ambient.of(context), child: RepaintBoundary(child: child)),
  );
}

class _Swayed extends SingleChildRenderObjectWidget {
  const _Swayed(this.sway, this.time, {super.child});
  final Sway sway;
  final ValueNotifier<double> time;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSway(sway, time);

  @override
  void updateRenderObject(BuildContext context, _RenderSway render) => render.follow(sway, time);
}

class _RenderSway extends RenderTransform {
  _RenderSway(this._sway, this._time)
    : super(transform: Matrix4.identity(), alignment: _sway.pivot) {
    _move();
  }

  Sway _sway;
  ValueNotifier<double> _time;
  double _shown = 1;

  void follow(Sway sway, ValueNotifier<double> time) {
    if (attached) _leave();
    _sway = sway;
    _time = time;
    if (attached) _join();
    alignment = sway.pivot;
    _move();
  }

  void _join() {
    _time.addListener(_move);
    _sway.also?.addListener(_move);
  }

  void _leave() {
    _time.removeListener(_move);
    _sway.also?.removeListener(_move);
  }

  void _move() {
    final time = _time.value;
    final at = _sway.slide?.call(time) ?? Offset.zero, big = _sway.scale?.call(time) ?? 1;
    transform = Matrix4.translationValues(at.dx, at.dy, 0)
      ..rotateZ(_sway.turn?.call(time) ?? 0)
      ..scaleByDouble(big, big, 1, 1);
    final shown = _sway.fade?.call(time) ?? 1;
    if (shown == _shown) return;
    _shown = shown;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
    _move();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shown >= 1) return super.paint(context, offset);
    if (_shown > 0) context.pushOpacity(offset, (_shown * 255).round(), super.paint);
  }
}
