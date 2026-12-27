import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// The render object widget behind `Glide`. Whenever it is painted, it compares
/// its place with the one before, so it costs nothing while nothing changes.
class GlideBox extends SingleChildRenderObjectWidget {
  const GlideBox({
    super.key,
    required this.calm,
    required this.fresh,
    required this.letters,
    required this.scroll,
    super.child,
  });
  final bool calm;
  final bool fresh;
  final TextScaler letters;
  final ScrollPosition? scroll;

  @override
  RenderObject createRenderObject(BuildContext context) => _update(RenderGlide(fresh: fresh));

  @override
  void updateRenderObject(BuildContext context, RenderGlide renderObject) => _update(renderObject);

  RenderGlide _update(RenderGlide render) => render
    ..calm = calm
    ..letters = letters
    ..scroll = scroll;
}

/// Gives the child of a [GlideBox] a layer of its own. So the child is not
/// painted again when it moves, and its picture can still be shown after it has
/// been removed.
class GlideSheet extends SingleChildRenderObjectWidget {
  const GlideSheet({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderGlideSheet();
}

/// The render object of a [GlideSheet]. [picture] is the child as it was last
/// painted.
class RenderGlideSheet extends RenderRepaintBoundary {
  OffsetLayer? get picture => layer as OffsetLayer?;
}

/// The sliver under the parts of a `GlideList`. It arranges how they move, and
/// paints those that have just been removed.
class GlideFloor extends SingleChildRenderObjectWidget {
  const GlideFloor({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderGlideFloor();
}

/// The course of one movement, which takes [Moves.brisk]. It begins with the
/// frame after the one in which something has changed, because that one may
/// take long.
class _Way {
  Duration? _changed, _began;

  /// Whether it has been painted at least once.
  bool get seen => _changed != null;

  /// How much of the time is over, 0 to 1.
  double t = 0;

  /// How much of the way is still ahead, 1 to 0.
  double get ahead => 1 - Moves.ease.transform(t);

  /// To be called whenever it is painted.
  void go() {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (now == (_changed ??= now)) return;
    t = math.min(1, (now - (_began ??= now)).inMicroseconds / Moves.brisk.inMicroseconds);
  }
}

/// The last picture of something that was removed. It fades while the gap
/// closes.
class _Gone {
  _Gone(OffsetLayer picture, this.from, this.size) : to = from {
    _picture.layer = picture;
  }
  final _picture = LayerHandle<OffsetLayer>();
  final Offset from;
  final Size size;
  final way = _Way();
  final _since = SchedulerBinding.instance.currentSystemFrameTimeStamp;

  /// The place where the gap it has left closes.
  Offset to;

  /// The share of the time after which it has faded away.
  static const _seen = .5;

  bool get over => _picture.layer == null || way.t >= _seen;

  void drop() => _picture.layer = null;

  void paint(PaintingContext context, Offset offset) {
    final ahead = way.ahead;
    context.pushClipRect(true, offset + Offset.lerp(to, from, ahead)!, _open(size, 0, ahead), (
      context,
      at,
    ) {
      context.pushOpacity(
        at,
        (255 * (1 - way.t / _seen)).round(),
        (context, at) => context.addLayer(_picture.layer!..offset = at),
      );
    });
  }
}

/// The part that is visible of something with this [size] while its room opens
/// from the height [from]. [open] runs from 0 to 1. The margin leaves space for
/// the shadow of a slip.
Rect _open(Size size, double from, double open) =>
    Rect.fromLTRB(-24, -24, size.width + 24, from + (size.height + 12 - from) * open);

/// A render object that holds [RenderGlide]s: the whole list, or one of them
/// with others inside. It sends them on their way when some come or go.
mixin GlideGround on RenderObject {
  final _gone = <_Gone>[];
  bool _changed = false, _due = false;

  /// To be called when something comes or goes in this frame. The arranging waits
  /// until the frame is painted, because only then does everything know its new
  /// place.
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
  _Gone _keep(OffsetLayer picture, Offset place, Size size) {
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

  /// Paints what was removed. It is called first, so that this lies under
  /// everything else.
  void _paintGone(PaintingContext context, Offset offset) {
    if (_gone.isEmpty) return;
    for (final gone in _gone) {
      gone.way.go();
      gone.over ? gone.drop() : gone.paint(context, offset);
    }
    _gone.removeWhere((gone) => gone.over);
    _again();
  }

  /// Decides where everything starts from. What comes, what goes and what was not
  /// on the screen before moves along with the thing above it, so that nothing
  /// lies over anything else on the way.
  void _arrange() {
    final all = <(RenderGlide, double)>[];
    void look(RenderObject node) {
      if (node is! RenderGlide) return node.visitChildren(look);
      if (node._place case final place? when node._ground == this) {
        all.add((node, node._on(this, place).dy));
      }
    }

    visitChildren(look);
    all.sort((a, b) => a.$2.compareTo(b.$2));

    /// The last thing that lay above [y].
    RenderGlide? above(double y) {
      (RenderGlide, double)? last;
      for (final (one, now) in all) {
        final was = now + one._off.dy;
        if (!one._comes && !one._late && was < y && (last == null || was > last.$2)) {
          last = (one, was);
        }
      }
      return last?.$1;
    }

    final gaps = <RenderGlide?, List<_Gone>>{};
    for (final one in _gone) {
      if (one.way.t == 0) gaps.putIfAbsent(above(one.from.dy), () => []).add(one);
    }

    /// How far things are from their place at this height of the page.
    var off = 0.0;
    void close(RenderGlide? above) {
      for (final one
          in (gaps[above] ?? <_Gone>[])..sort((a, b) => a.from.dy.compareTo(b.from.dy))) {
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

/// The render object of a [GlideFloor].
class RenderGlideFloor extends RenderProxySliver with GlideGround {
  /// Whether something from [top] on, [height] tall, is on the screen. Most of
  /// what goes has been scrolled away.
  bool sees(double top, double height) =>
      top + height > constraints.scrollOffset &&
      top < constraints.scrollOffset + constraints.remainingPaintExtent;

  /// How often it has been painted. A child that has missed a painting was off
  /// the screen.
  int paints = 0;

  /// Scrolls to where [descendant] will be once everything has come to rest, such
  /// as a text field when the keyboard opens.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) => RenderGlide.atRest(
    () => super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    paints++;
    _paintGone(context, offset - Offset(0, constraints.scrollOffset));
    super.paint(context, offset);
  }
}

/// The render object of a [GlideBox]. It remembers where it was last painted, and
/// when its place has jumped it paints itself on the way from there.
class RenderGlide extends RenderProxyBox with GlideGround {
  RenderGlide({required this._fresh});
  bool calm = false;
  TextScaler? letters;
  ScrollPosition? scroll;

  /// The smallest move and the smallest growth that are animated, in pixels. One
  /// more line of text appears at once, because somebody may be typing it.
  static const _least = 16.0, _lines = 32.0;

  static bool _atRest = false;

  /// See `Glide.atRest`.
  static R atRest<R>(R Function() measure) {
    final before = _atRest;
    _atRest = true;
    try {
      return measure();
    } finally {
      _atRest = before;
    }
  }

  /// Whether it is new on the page and has not been painted yet.
  bool _fresh;

  /// The state at the last painting: its place and the render object that place
  /// is measured in, how far the page was scrolled, and its width with the text
  /// scale. Then the times when it last moved and last grew.
  Offset? _place;
  RenderObject? _in;
  double? _pixels;
  (double, TextScaler?)? _shape;
  Duration? _moved, _grown;

  /// When it was last painted, the number of that painting of the page, its
  /// height then, and how much height it had lost since the painting before.
  Duration? _painted;
  int? _paints;
  double _height = 0, _less = 0;

  /// How far it was from its place when it set out, and the way from there.
  Offset _behind = Offset.zero;
  _Way? _way;

  /// The movement in which it opens room for itself, and its height before that,
  /// 0 for a newcomer.
  _Way? _opening;
  double _had = 0;

  /// The picture it left behind when it was removed.
  _Gone? _left;

  Offset get _off => _way == null ? Offset.zero : _behind * _way!.ahead;

  /// How much height it has lost in this very frame.
  double get _shorter => _painted == SchedulerBinding.instance.currentFrameTimeStamp ? _less : 0;

  /// Whether it is a newcomer that has not begun to open yet.
  bool get _comes => _opening?.t == 0 && _had == 0;

  /// Whether its old place is unknown in this very frame, because it has only just
  /// come into view or the page has been scrolled.
  bool get _late =>
      (_unseen || _scrolled) && _painted == SchedulerBinding.instance.currentFrameTimeStamp;
  bool _unseen = false, _scrolled = false;

  void _setOut(Offset behind) {
    _behind = behind;
    _way = behind == Offset.zero ? null : (_Way()..go());
  }

  /// Its place inside the nearest repaint boundary or sliver around it, and that
  /// render object. When only that one moves, this is not painted again.
  (Offset, RenderObject?) _find() {
    var at = Offset.zero;
    RenderObject node = this;
    while (true) {
      final data = node.parentData, up = node.parent;
      if (data is SliverMultiBoxAdaptorParentData) {
        return (at + Offset(0, data.layoutOffset ?? 0), up);
      }
      if (data is BoxParentData) at += data.offset;
      if (up is! RenderBox || up.isRepaintBoundary) return (at, up);
      node = up;
    }
  }

  /// The [GlideGround] it lies on. Null when there is none, or when something in
  /// between is partly transparent.
  GlideGround? get _ground {
    var node = _in;
    if (node is RenderSliver) {
      return node.parent is RenderGlideFloor ? node.parent! as RenderGlideFloor : null;
    }
    while (node is RenderBox && node is! RenderGlide) {
      if (node is RenderOpacity && node.opacity < 1 ||
          node is RenderAnimatedOpacity && node.opacity.value < 1) {
        return null;
      }
      node = node.parent;
    }
    return node is RenderGlide ? node : null;
  }

  /// Where a [place] in [_in] lies on the [ground].
  Offset _on(GlideGround ground, Offset place) => ground is RenderGlide && _in != ground.child
      ? MatrixUtils.transformPoint(_in!.getTransformTo(ground.child), place)
      : place;

  /// Whether [before] was only a frame ago. Then the change is part of an
  /// animation that somebody else runs, and is not a jump.
  bool _justNow(Duration? before) =>
      before != null &&
      SchedulerBinding.instance.currentFrameTimeStamp - before < const Duration(milliseconds: 40);

  void _look() {
    _opening?.go();
    if (_way case final way?) {
      way.go();
      if (way.t == 1) {
        _way = null;
        // Screen readers still have the place where it set out.
        markNeedsSemanticsUpdate();
      }
    }
    final (place, around) = _find();
    final now = SchedulerBinding.instance.currentFrameTimeStamp,
        was = _place,
        pixels = scroll?.pixels,
        shape = (size.width, letters),
        turned = shape != _shape;
    final paints = around is RenderSliver && around.parent is RenderGlideFloor
        ? (around.parent! as RenderGlideFloor).paints
        : null;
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
      if (!calm && !turned && !goesOn && _opening == null && -_less >= _lines) {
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
      // A newcomer fades in a little later, when the others have made room.
      final seen = _had > 0 ? 1.0 : ((opening.t - .1) / .5).clamp(0.0, 1.0);
      if (seen > 0) {
        context.pushClipRect(
          true,
          to,
          _open(size, _had, 1 - opening.ahead),
          (context, at) => _had > 0
              ? _paint(context, at)
              : context.pushOpacity(at, (seen * 255).round(), _paint),
        );
      }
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
      result.addWithPaintOffset(
        offset: _off,
        position: position,
        hitTest: (result, position) => super.hitTestChildren(result, position: position),
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final off = _atRest ? Offset.zero : _off;
    transform.translateByDouble(off.dx, off.dy, 0, 1);
    super.applyPaintTransform(child, transform);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    // It was not removed, only moved to another place in the tree. So the
    // picture it left behind is dropped, and it has no old place there.
    _left?.drop();
    _left = _place = _in = null;
  }

  @override
  void detach() {
    // When the thing it lay in is removed as well, that one leaves a picture
    // with everything on it, and this one needs none.
    if (_place case final place? when !calm && _opening == null && (_in?.attached ?? false)) {
      final ground = _ground, picture = (child as RenderGlideSheet?)?.picture;
      if (ground != null && picture != null) {
        final at = _on(ground, place + _off);
        if (ground is! RenderGlideFloor || ground.sees(at.dy, size.height)) {
          _left = ground._keep(picture, at, size);
        }
      }
    }
    super.detach();
  }
}
