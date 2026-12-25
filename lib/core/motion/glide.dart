import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../ui/rows.dart' show SectionHead;
import 'motion.dart';

/// Moves its child to its new place when the things around it come, go or
/// change their size at one stroke. A newcomer, or something that has grown,
/// opens room for itself, and what has gone is seen a moment longer while the
/// others close over it. What moves or grows by itself, a little on every frame,
/// is only followed.
///
/// Pages, piles, headings and rows of the kit are made of these. A list needs
/// nothing but a key for every row, so that it is known again in its new place.
class Glide extends StatefulWidget {
  const Glide({super.key, this.fresh, required this.child});

  /// It has just come to a page that was there before. When null, that is found
  /// out from the [Glide] around it.
  final bool? fresh;
  final Widget child;

  /// Whether something that is built now comes to a page that was there before.
  /// Then it is brought in by a [Glide], and needs no beginning of its own.
  static bool comes(BuildContext context) => context.findAncestorStateOfType<_GlideState>()?._comes ?? false;

  /// Measures where things will lie once they have come to rest, for scrolling
  /// to one of them.
  static R atRest<R>(R Function() measure) {
    final before = _RenderGlide._atRest;
    _RenderGlide._atRest = true;
    try {
      return measure();
    } finally {
      _RenderGlide._atRest = before;
    }
  }

  @override
  State<Glide> createState() => _GlideState();
}

/// What lies on a page, from top to bottom, as a sliver. Each part is a [Glide],
/// so when one comes, goes or grows, the others move out of its way. Headings
/// are known by their words, whatever they count. Other parts of the same kind
/// that come and go want a key.
class GlideList extends StatefulWidget {
  const GlideList({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideList> createState() => _GlideListState();
}

class _GlideListState extends State<GlideList> with _Parts {
  // The boundary of a Glide is inside of it: from outside it would never be
  // painted when only its place has changed.
  @override
  Widget build(BuildContext context) => _Floor(child: SliverList(delegate: SliverChildListDelegate(_glides(widget.children), addRepaintBoundaries: false)));
}

/// The same as a [GlideList] for a part of a page: a heading and its rows, or
/// what a search has found.
class GlideColumn extends StatefulWidget {
  const GlideColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideColumn> createState() => _GlideColumnState();
}

class _GlideColumnState extends State<GlideColumn> with _Parts {
  @override
  Widget build(BuildContext context) => Glide(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _glides(widget.children)));
}

mixin _Parts<T extends StatefulWidget> on State<T> {
  /// What was there the last time, from top to bottom.
  List<Object>? _before;

  /// How often something has changed its place among the others.
  final _moves = <Object, int>{};

  static final _count = RegExp(r'\d+');

  List<Widget> _glides(List<Widget> children) {
    final alike = <Object, int>{}, before = _before;
    Object name(Widget part) {
      if (part.key case final key?) return (part.runtimeType, key);
      final kind = part is SectionHead ? part.title.replaceAll(_count, '') : part.runtimeType;
      return (kind, alike.update(kind, (n) => n + 1, ifAbsent: () => 0));
    }

    final names = _before = [for (final part in children) name(part)];
    final stays = before == null ? names.toSet() : _inOrder(before, names);
    for (final name in {...?before}.intersection({...names}).difference(stays)) {
      _moves.update(name, (n) => n + 1, ifAbsent: () => 1);
    }
    return [
      for (final (i, part) in children.indexed) Glide(key: ValueKey((names[i], _moves[names[i]])), fresh: !stays.contains(names[i]), child: part),
    ];
  }
}

/// The most of [now] that has followed each other in the same order [before].
/// Anything else would have to pass over the others, so it goes there and comes
/// here instead.
Set<Object> _inOrder(List<Object> before, List<Object> now) {
  final at = {for (final (i, one) in before.indexed) one: i};
  final both = [for (final one in now) if (at.containsKey(one)) one];
  // The longest row that ends with each of them: how many are in it, and which
  // comes before.
  final length = <int>[], last = <int>[];
  var end = -1;
  for (var i = 0; i < both.length; i++) {
    var most = 0, from = -1;
    for (var k = i - 1; k >= most; k--) {
      if (length[k] > most && at[both[k]]! < at[both[i]]!) (most, from) = (length[k], k);
    }
    length.add(most + 1);
    last.add(from);
    if (end < 0 || length[i] > length[end]) end = i;
  }
  return {for (var i = end; i >= 0; i = last[i]) both[i]};
}

class _GlideState extends State<Glide> {
  final _born = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  late final _GlideState? _around;
  late final bool _fresh;

  /// It, or something that it lies on, has just come.
  bool get _comes => _born == SchedulerBinding.instance.currentSystemFrameTimeStamp && (_fresh || (_around?._comes ?? false));

  @override
  void initState() {
    super.initState();
    _around = context.findAncestorStateOfType<_GlideState>();
    _fresh = widget.fresh ?? (_around != null && _around._born != _born);
  }

  @override
  Widget build(BuildContext context) => _GlideBox(calm: context.calm, fresh: _fresh, letters: MediaQuery.textScalerOf(context), scroll: Scrollable.maybeOf(context)?.position, child: _Sheet(child: widget.child));
}

class _GlideBox extends SingleChildRenderObjectWidget {
  const _GlideBox({required this.calm, required this.fresh, required this.letters, required this.scroll, super.child});
  final bool calm;
  final bool fresh;
  final TextScaler letters;
  final ScrollPosition? scroll;

  @override
  RenderObject createRenderObject(BuildContext context) => _update(_RenderGlide(fresh: fresh));

  @override
  void updateRenderObject(BuildContext context, _RenderGlide render) => _update(render);

  _RenderGlide _update(_RenderGlide render) => render
    ..calm = calm
    ..letters = letters
    ..scroll = scroll;
}

/// Paints what lies on a [Glide] by itself. So nothing is painted again when it
/// moves, and its picture is still there when it has gone.
class _Sheet extends SingleChildRenderObjectWidget {
  const _Sheet({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSheet();
}

class _RenderSheet extends RenderRepaintBoundary {
  OffsetLayer? get picture => layer as OffsetLayer?;
}

/// What the parts of a [GlideList] lie on.
class _Floor extends SingleChildRenderObjectWidget {
  const _Floor({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFloor();
}

/// A way of [Moves.brisk]. It begins with the frame after the one in which
/// something has changed, for that one may take long.
class _Way {
  Duration? _changed, _began;

  /// Whether anybody has been there to see it.
  bool get seen => _changed != null;

  /// How much of the time is over.
  double t = 0;

  /// How much of the way is still ahead.
  double get ahead => 1 - Moves.ease.transform(t);

  /// To be called whenever it is painted.
  void go() {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (now == (_changed ??= now)) return;
    t = math.min(1, (now - (_began ??= now)).inMicroseconds / Moves.brisk.inMicroseconds);
  }
}

/// Something that has gone, as it was last seen.
class _Gone {
  _Gone(OffsetLayer picture, this.from, this.size) : to = from {
    _picture.layer = picture;
  }
  final _picture = LayerHandle<OffsetLayer>();
  final Offset from;
  final Size size;
  final way = _Way();
  final _since = SchedulerBinding.instance.currentSystemFrameTimeStamp;

  /// Where the gap it has left closes.
  Offset to;

  /// How much of the time it is seen.
  static const _seen = .5;

  bool get over => _picture.layer == null || way.t >= _seen;

  void drop() => _picture.layer = null;

  void paint(PaintingContext context, Offset offset) {
    final ahead = way.ahead;
    context.pushClipRect(true, offset + Offset.lerp(to, from, ahead)!, _open(size, 0, ahead), (context, at) {
      context.pushOpacity(at, (255 * (1 - way.t / _seen)).round(), (context, at) => context.addLayer(_picture.layer!..offset = at));
    });
  }
}

/// What is seen of something with this [size] while its room opens [from] a
/// smaller height. The shadow of a slip reaches out of it a little.
Rect _open(Size size, double from, double open) => Rect.fromLTRB(-24, -24, size.width + 24, from + (size.height + 12 - from) * open);

/// Something that things lie on which come and go.
mixin _Ground on RenderObject {
  final _gone = <_Gone>[];
  bool _changed = false, _due = false;

  /// Something comes or goes with this frame. Once it is painted all have found
  /// their places, and nobody has seen yet where they come from.
  void _change() {
    if (_changed) return;
    _changed = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _changed = false;
      if (attached) _arrange();
    });
  }

  /// Keeps the picture of something that lay here until now. Under another page
  /// nobody sees it go, so there it is only kept until the next change.
  _Gone keep(OffsetLayer picture, Offset place, Size size) {
    final gone = _Gone(picture, place, size);
    for (final one in _gone) {
      if (!one.way.seen && one._since != gone._since) one.drop();
    }
    _gone
      ..removeWhere((one) => one.over)
      ..add(gone);
    _change();
    markNeedsPaint();
    return gone;
  }

  /// Paints once more with the next frame.
  void _again() {
    if (_due) return;
    _due = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _due = false;
      if (attached) markNeedsPaint();
    });
  }

  /// What has gone lies under everything else.
  void _paintGone(PaintingContext context, Offset offset) {
    if (_gone.isEmpty) return;
    for (final gone in _gone) {
      gone.way.go();
      gone.over ? gone.drop() : gone.paint(context, offset);
    }
    _gone.removeWhere((gone) => gone.over);
    _again();
  }

  /// What comes, what goes, and what was not on the screen yet, keep to the
  /// thing above them, which may be about to move itself. So nothing lies over
  /// anything else on the way.
  void _arrange() {
    final all = <(_RenderGlide, double)>[];
    void look(RenderObject node) {
      if (node is! _RenderGlide) return node.visitChildren(look);
      if (node._place case final place?) all.add((node, node._on(this, place).dy));
    }

    visitChildren(look);
    all.sort((a, b) => a.$2.compareTo(b.$2));

    /// The last thing that lay above [y].
    _RenderGlide? above(double y) {
      (_RenderGlide, double)? last;
      for (final (one, now) in all) {
        final was = now + one._off.dy;
        if (!one._comes && !one._late && was < y && (last == null || was > last.$2)) last = (one, was);
      }
      return last?.$1;
    }

    final gaps = <_RenderGlide?, List<_Gone>>{};
    for (final one in _gone) {
      if (one.way.t == 0) gaps.putIfAbsent(above(one.from.dy), () => []).add(one);
    }

    /// How far things are from their place at this height of the page.
    var off = 0.0;
    void close(_RenderGlide? above) {
      for (final one in (gaps[above] ?? <_Gone>[])..sort((a, b) => a.from.dy.compareTo(b.from.dy))) {
        one.to = one.from - Offset(0, off);
        off += one.size.height;
      }
    }

    close(null);
    for (final (one, _) in all) {
      if (one._comes) {
        one._setOut(Offset(0, off));
        off -= one.size.height;
      } else if (one._late) {
        one._setOut(Offset(0, off));
      } else {
        off = one._off.dy + one._shorter;
        close(one);
      }
    }
  }

  @override
  void dispose() {
    for (final gone in _gone) {
      gone.drop();
    }
    super.dispose();
  }
}

class _RenderFloor extends RenderProxySliver with _Ground {
  /// Whether something from [top] on, [height] tall, is on the screen. Most of
  /// what goes has been scrolled away.
  bool sees(double top, double height) => top + height > constraints.scrollOffset && top < constraints.scrollOffset + constraints.remainingPaintExtent;

  /// How often it has been painted. What is off the screen misses it.
  int paints = 0;

  /// A field with the keyboard is brought into view where it will be.
  @override
  void showOnScreen({RenderObject? descendant, Rect? rect, Duration duration = Duration.zero, Curve curve = Curves.ease}) =>
      Glide.atRest(() => super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve));

  @override
  void paint(PaintingContext context, Offset offset) {
    paints++;
    _paintGone(context, offset - Offset(0, constraints.scrollOffset));
    super.paint(context, offset);
  }
}

class _RenderGlide extends RenderProxyBox with _Ground {
  _RenderGlide({required this._fresh});
  bool calm = false;
  TextScaler? letters;
  ScrollPosition? scroll;

  /// Less than this is no jump.
  static const _least = 16.0;

  static bool _atRest = false;

  /// Has never been painted, and is new to the page.
  bool _fresh;

  /// Where it lay when it was last painted and in what, how far the page had
  /// been scrolled, how wide it was and its letters how large, and when it moved
  /// and when it grew for the last time.
  Offset? _place;
  RenderObject? _in;
  double? _pixels;
  (double, TextScaler?)? _shape;
  Duration? _moved, _grown;

  /// When it was last painted, as which painting of the page, how high it was,
  /// and by how much more before.
  Duration? _painted;
  int? _paints;
  double _height = 0, _less = 0;

  /// How far it was from its place when it set out, and the way from there.
  Offset _behind = Offset.zero;
  _Way? _way;

  /// The time in which it opens room for itself, and how high it was before.
  _Way? _opening;
  double _had = 0;

  /// What it has left behind, should it have gone.
  _Gone? _left;

  Offset get _off => _way == null ? Offset.zero : _behind * _way!.ahead;

  /// How much of its height it has lost with this very frame.
  double get _shorter => _painted == SchedulerBinding.instance.currentFrameTimeStamp ? _less : 0;

  /// It has come with this very frame.
  bool get _comes => _opening?.t == 0 && _had == 0;

  /// With this very frame it has come into view, though it was on the page
  /// before, or the page has been scrolled. Where it was cannot be told then.
  bool get _late => (_unseen || _scrolled) && _painted == SchedulerBinding.instance.currentFrameTimeStamp;
  bool _unseen = false, _scrolled = false;

  void _setOut(Offset behind) {
    _behind = behind;
    _way = behind == Offset.zero ? null : (_Way()..go());
  }

  /// Its place in whatever is painted by itself around it. It is not painted
  /// again when only that one moves.
  (Offset, RenderObject?) _find() {
    var at = Offset.zero;
    RenderObject node = this;
    while (true) {
      final data = node.parentData, up = node.parent;
      if (data is SliverMultiBoxAdaptorParentData) return (at + Offset(0, data.layoutOffset ?? 0), up);
      if (data is BoxParentData) at += data.offset;
      if (up is! RenderBox || up.isRepaintBoundary) return (at, up);
      node = up;
    }
  }

  /// What it lies on, if it can be seen there.
  _Ground? get _ground {
    var node = _in;
    if (node is RenderSliver) return node.parent is _RenderFloor ? node.parent! as _RenderFloor : null;
    while (node is RenderBox && node is! _RenderGlide) {
      if (node is RenderOpacity && node.opacity < 1 || node is RenderAnimatedOpacity && node.opacity.value < 1) return null;
      node = node.parent;
    }
    return node is _RenderGlide ? node : null;
  }

  /// Where a [place] in [_in] lies on the [ground].
  Offset _on(_Ground ground, Offset place) => ground is _RenderGlide && _in != ground.child ? MatrixUtils.transformPoint(_in!.getTransformTo(ground.child), place) : place;

  /// What it did a frame ago, it goes on with by itself.
  bool _justNow(Duration? before) => before != null && SchedulerBinding.instance.currentFrameTimeStamp - before < const Duration(milliseconds: 40);

  void _look() {
    _opening?.go();
    if (_way case final way?) {
      way.go();
      if (way.t == 1) {
        _way = null;
        // A screen reader was told where it set out.
        markNeedsSemanticsUpdate();
      }
    }
    final (place, around) = _find();
    final now = SchedulerBinding.instance.currentFrameTimeStamp, was = _place, pixels = scroll?.pixels, shape = (size.width, letters), turned = shape != _shape;
    final paints = around is RenderSliver && around.parent is _RenderFloor ? (around.parent! as _RenderFloor).paints : null;
    _unseen = was == null || paints != null && paints - 1 != _paints;
    _scrolled = pixels != _pixels;
    _painted = now;
    _paints = paints;
    _less = was == null ? 0 : _height - size.height;
    _height = size.height;
    _place = place;
    _in = around;
    _pixels = pixels;
    _shape = shape;
    if (_less < 0) {
      final goesOn = _justNow(_grown);
      _grown = now;
      if (!calm && !turned && !goesOn && _opening == null && -_less >= _least) {
        _had = size.height + _less;
        _opening = _Way()..go();
      }
    }
    if (was == null) {
      if (_fresh && !calm && !(scroll?.isScrollingNotifier.value ?? false)) {
        if (_ground case final ground?) {
          _had = 0;
          _opening = _Way()..go();
          ground._change();
        }
      }
      _fresh = false;
      return;
    }
    if (was == place) return;
    final goesOn = _justNow(_moved);
    _moved = now;
    if (calm || _late || turned || goesOn || (was - place).distance < _least) return;
    _setOut(_off + was - place);
    _ground?._change();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _look();
    // Where it comes from is only known after this frame.
    if (_unseen && !_comes && (_ground?._changed ?? false)) return _again();
    final to = offset + _off;
    if (_opening case final opening? when opening.t < 1) {
      _again();
      // The others are ahead of a newcomer.
      final seen = _had > 0 ? 1.0 : ((opening.t - .1) / .5).clamp(0.0, 1.0);
      if (seen > 0) context.pushClipRect(true, to, _open(size, _had, 1 - opening.ahead), (context, at) => _had > 0 ? _paint(context, at) : context.pushOpacity(at, (seen * 255).round(), _paint));
    } else {
      _opening = null;
      _paint(context, to);
    }
    if (_way != null) _again();
  }

  void _paint(PaintingContext context, Offset offset) {
    _paintGone(context, offset);
    super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(offset: _off, position: position, hitTest: (result, position) => super.hitTestChildren(result, position: position));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final off = _atRest ? Offset.zero : _off;
    transform.translateByDouble(off.dx, off.dy, 0, 1);
    super.applyPaintTransform(child, transform);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    // It has not gone, it was only taken somewhere else.
    _left?.drop();
    _left = _place = null;
  }

  @override
  void detach() {
    // What it lay in may go too, with all that is on it.
    if (!calm && _opening == null && (_in?.attached ?? false)) {
      final ground = _ground, picture = (child as _RenderSheet?)?.picture;
      if (ground != null && picture != null) {
        final place = _on(ground, _place! + _off);
        if (ground is! _RenderFloor || ground.sees(place.dy, size.height)) _left = ground.keep(picture, place, size);
      }
    }
    super.detach();
  }
}
