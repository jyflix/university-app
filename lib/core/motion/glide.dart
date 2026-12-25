import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Moves its child to its new place when the things around it come, go or
/// change their size at one stroke. A newcomer fades in, while the others make
/// room. What moves by itself, a little on every frame, is only followed.
///
/// Pages, piles and rows of the kit are made of these. A list needs nothing but
/// a key for every row, so that it is known again in its new place.
class Glide extends StatefulWidget {
  const Glide({super.key, this.fresh, required this.child});

  /// It has just come to a page that was there before. When null, that is found
  /// out from the [Glide] around it.
  final bool? fresh;
  final Widget child;

  @override
  State<Glide> createState() => _GlideState();
}

/// What lies on a page, from top to bottom, as a sliver. Each part is a [Glide],
/// so when one comes, goes or grows, the others move out of its way. Parts of
/// the same kind that come and go want a key.
class GlideList extends StatefulWidget {
  const GlideList({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideList> createState() => _GlideListState();
}

class _GlideListState extends State<GlideList> {
  /// What was there the last time.
  Set<Object>? _known;

  @override
  Widget build(BuildContext context) {
    final kinds = <Type, int>{}, known = _known;
    Object name(Widget part) => part.key ?? (part.runtimeType, kinds.update(part.runtimeType, (n) => n + 1, ifAbsent: () => 0));
    final names = [for (final part in widget.children) name(part)];
    _known = names.toSet();
    final parts = [
      for (final (i, part) in widget.children.indexed) Glide(key: ValueKey(names[i]), fresh: known != null && !known.contains(names[i]), child: part),
    ];
    // The boundary of a Glide is inside of it: from outside it would never be
    // painted when only its place has changed.
    return SliverList(delegate: SliverChildListDelegate(parts, addRepaintBoundaries: false));
  }
}

class _GlideState extends State<Glide> with SingleTickerProviderStateMixin {
  final _born = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  late final bool _fresh;

  @override
  void initState() {
    super.initState();
    final around = context.findAncestorStateOfType<_GlideState>();
    _fresh = widget.fresh ?? (around != null && around._born != _born);
  }

  @override
  Widget build(BuildContext context) => _GlideBox(vsync: this, calm: context.calm, fresh: _fresh, scroll: Scrollable.maybeOf(context)?.position, child: RepaintBoundary(child: widget.child));
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({required this.vsync, required this.calm, required this.fresh, required this.scroll, super.child});
  final TickerProvider vsync;
  final bool calm;
  final bool fresh;
  final ScrollPosition? scroll;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlide(vsync, fresh: fresh && !calm)
    ..calm = calm
    ..scroll = scroll;

  @override
  void updateRenderObject(BuildContext context, _RenderGlide render) => render
    ..calm = calm
    ..scroll = scroll;
}

class _RenderGlide extends RenderProxyBox {
  _RenderGlide(this._vsync, {required bool fresh}) : _fades = fresh;
  final TickerProvider _vsync;
  bool calm = false;
  ScrollPosition? scroll;

  /// Less than this is no jump.
  static const _least = 16.0;

  AnimationController? _c;

  /// Begins with the next frame.
  bool _due = false;

  /// Has not been seen before.
  bool _fades;

  /// Where it lay when it was last painted, how far the page had been scrolled,
  /// and when that changed for the last time.
  Offset? _place;
  double? _pixels;
  Duration? _moved;

  /// How far it was from its place when it set out.
  Offset _behind = Offset.zero;

  double get _t => _due ? 0 : _c?.value ?? 1;
  Offset get _off => _behind * (1 - Moves.ease.transform(_t));

  /// A newcomer waits until the others have made room.
  double get _seen => _fades ? ((_t - .3) / .6).clamp(0, 1) : 1;

  /// Its place on the page, or in whatever is painted by itself around it.
  Offset _find() {
    var at = Offset.zero;
    RenderObject node = this;
    while (true) {
      final data = node.parentData;
      if (data is SliverMultiBoxAdaptorParentData) return at + Offset(0, data.layoutOffset ?? 0);
      if (data is BoxParentData) at += data.offset;
      final up = node.parent;
      if (up is! RenderBox || up is _RenderGlide || up.isRepaintBoundary) return at;
      node = up;
    }
  }

  void _look() {
    final place = _find(), was = _place, pixels = scroll?.pixels, scrolled = pixels != _pixels;
    _place = place;
    _pixels = pixels;
    if (was == null) {
      if (_fades) _setOut();
      return;
    }
    if (was == place) return;
    final now = SchedulerBinding.instance.currentFrameTimeStamp, before = _moved;
    _moved = now;
    final alone = before != null && now - before < const Duration(milliseconds: 40);
    if (calm || scrolled || alone || (was - place).distance < _least) return;
    _behind = _off + was - place;
    _setOut();
  }

  void _setOut() {
    if (_due) return;
    _due = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _due = false;
      if (!attached) return;
      final c = _c ??= AnimationController(vsync: _vsync, duration: Moves.brisk)
        ..addListener(markNeedsPaint)
        ..addStatusListener(_arrived);
      c.forward(from: 0);
    });
  }

  void _arrived(AnimationStatus status) {
    if (!status.isCompleted) return;
    _fades = false;
    // A screen reader was told where it set out.
    markNeedsSemanticsUpdate();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _look();
    final to = offset + _off, seen = _seen;
    if (seen >= 1) return super.paint(context, to);
    if (seen > 0) context.pushOpacity(to, (seen * 255).round(), super.paint);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(offset: _off, position: position, hitTest: (result, position) => super.hitTestChildren(result, position: position));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final off = _off;
    transform.translateByDouble(off.dx, off.dy, 0, 1);
    super.applyPaintTransform(child, transform);
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }
}
