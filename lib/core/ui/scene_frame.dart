import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/ambient.dart';
import '../motion/glide.dart';
import '../motion/motion.dart';
import 'buttons.dart';
import 'me_button.dart';
import 'page_scroll.dart';
import 'scene_title.dart';
import 'settles.dart';

/// How a scene ends and the page begins. The edge is painted in the page's
/// ground colour, so the campus lawn simply becomes the list below it.
enum SceneEdge {
  /// A soft rise in the ground.
  lawn,

  /// A straight counter or shelf.
  flat,

  /// The scalloped edge of an awning.
  scallop,

  /// Torn paper.
  torn,
}

/// An extra round button in the top bar of a scene.
class SceneAction {
  const SceneAction(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// What [SceneHome] and [ScenePage] share: the picture, the list under it, and
/// the bar that takes over once the picture has gone.
class SceneFrame extends StatefulWidget {
  const SceneFrame({
    super.key,
    required this.scene,
    required this.headline,
    required this.title,
    required this.height,
    required this.ink,
    required this.edge,
    required this.actions,
    required this.controller,
    required this.leading,
    required this.children,
    this.trailing,
    this.overlap = 0,
    this.spill = false,
    this.padBottom = true,
  });
  final Widget scene;
  final Widget? headline;
  final String title;
  final double height;
  final double overlap;
  final Color ink;
  final SceneEdge edge;
  final bool spill;
  final List<SceneAction> actions;
  final ScrollController? controller;
  final Widget Function(BuildContext context, Color fill, Color ink) leading;
  final Widget Function(BuildContext context, Color fill, Color ink)? trailing;
  final List<Widget> children;
  final bool padBottom;

  @override
  State<SceneFrame> createState() => _SceneFrameState();
}

class _SceneFrameState extends State<SceneFrame> {
  late final _own = PageScroll();
  ScrollController get _scroll => widget.controller ?? _own;

  /// Keeps the state of the headline while the mask around it comes and goes.
  final _headline = GlobalKey();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  /// How far the page scrolls until the picture is gone.
  double _gone(BuildContext context) =>
      widget.height - widget.overlap - SceneTitle.topOf(context) + 6;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Settles(
        from: _gone(context) - _Bar.fading,
        to: _gone(context),
        child: CustomScrollView(
          controller: _scroll,
          paintOrder: SliverPaintOrder.lastIsTop,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(child: _picture(context)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              sliver: GlideList(children: widget.children),
            ),
            _Foot(
              widget.padBottom ? MediaQuery.paddingOf(context).bottom + 40 : 24,
              gone: _gone(context),
            ),
          ],
        ),
      ),
      _Bar(widget, scroll: _scroll, gone: _gone(context)),
    ],
  );

  Widget _picture(BuildContext context) {
    final height = widget.height;
    final ends = widget.headline == null
        ? const <double>[]
        : SceneTitle.endsOf(context, widget.headline!);
    return SizedBox(
      height: height - widget.overlap,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: height,
        maxHeight: height,
        child: AnimatedBuilder(
          animation: _scroll,
          child: RepaintBoundary(child: widget.scene),
          builder: (context, scene) {
            final pull = math.max(0.0, -_offset);
            // The scene stops moving once the bar covers it.
            final living = AmbientRest(resting: _offset >= _gone(context), child: scene!);
            final slide = widget.spill ? 0.0 : math.max(0.0, _offset) * .42;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: -pull,
                  height: height + pull,
                  child: widget.spill
                      ? living
                      : ClipRect(
                          child: Transform.translate(offset: Offset(0, slide), child: living),
                        ),
                ),
                if (widget.headline != null)
                  Positioned(
                    left: Gap.page,
                    right: Gap.page,
                    top: SceneTitle.topOf(context) + slide * .5,
                    child: _underBar(context, _offset - slide * .5, ends, widget.headline!),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: 36,
                  child: IgnorePointer(
                    child: CustomPaint(painter: _EdgePainter(widget.edge, context.hues.ground)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// How far a part of the headline goes up, in pixels, before it reaches the row
  /// with the face.
  static const _air = 12.0;

  /// The headline after it has gone up by [up]. Its parts, the lines above each
  /// other, end at [ends]. A part that reaches the row with the face fades out as
  /// a whole. So the two never cover each other, and no line is ever cut in half.
  Widget _underBar(BuildContext context, double up, List<double> ends, Widget headline) {
    double top(int part) => part == 0 ? 0 : ends[part - 1];
    var out = 0;
    while (out < ends.length && up > top(out) + _air) {
      out++;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: out.toDouble()),
      duration: context.motion(Moves.quick),
      child: KeyedSubtree(key: _headline, child: headline),
      builder: (context, out, line) {
        if (out <= 0) return line!;
        if (out >= ends.length) {
          return Opacity(opacity: 0, alwaysIncludeSemantics: true, child: line);
        }
        // How much of a part is still visible. With a quick finger it fades with
        // the distance, because the timed fade would be too slow.
        double left(int part) =>
            math.min(1 - (out - part).clamp(0, 1), 1 - ((up - top(part) - _air) / 24).clamp(0, 1));
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (_) => ui.Gradient.linear(
            Offset.zero,
            Offset(0, ends.last),
            [
              for (var i = 0; i < ends.length; i++)
                ...List.filled(2, Color.fromRGBO(0, 0, 0, left(i))),
            ],
            [
              for (var i = 0; i < ends.length; i++) ...[top(i) / ends.last, ends[i] / ends.last],
            ],
          ),
          child: line,
        );
      },
    );
  }
}

/// The room under the page. If the page would end with a small rest of the
/// picture still in sight, the room grows until the picture can scroll away.
/// Otherwise the bar would lie on that rest.
class _Foot extends StatelessWidget {
  const _Foot(this.height, {required this.gone});
  final double height;
  final double gone;

  static const _nearly = 90.0;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      final end = c.precedingScrollExtent + height - c.viewportMainAxisExtent;
      return SliverToBoxAdapter(
        child: SizedBox(height: end < gone && end > gone - _nearly ? height + gone - end : height),
      );
    },
  );
}

/// The bar of a [SceneFrame]. It fades in as a whole once hardly anything is left
/// of the picture, and always before the list reaches it. It is rebuilt only
/// when scrolling changes its look, which is not the case over most of the way.
class _Bar extends StatefulWidget {
  const _Bar(this.page, {required this.scroll, required this.gone});
  final SceneFrame page;
  final ScrollController scroll;

  /// How far the page scrolls until the picture is gone.
  final double gone;

  /// The last pixels of scrolling before the picture is gone. The bar appears
  /// halfway through them, and a page never comes to rest inside them.
  static const fading = 24.0;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  late var _at = _read();

  /// What the scroll position means for the bar: how far the buttons have changed
  /// to the fill that stands out from anything below them (0 to 1), whether the
  /// bar should show, and how much of it has to be visible at least (0 to 1).
  (double, bool, double) _read() {
    final at = widget.scroll.hasClients ? widget.scroll.offset : 0.0, past = at - widget.gone;
    return (
      ((at - 20) / 40).clamp(0, 1),
      past > -_Bar.fading / 2,
      (past / _Bar.fading).clamp(0, 1),
    );
  }

  void _heard() {
    if (_read() != _at) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_heard);
  }

  @override
  void didUpdateWidget(_Bar old) {
    super.didUpdateWidget(old);
    if (old.scroll == widget.scroll) return;
    old.scroll.removeListener(_heard);
    widget.scroll.addListener(_heard);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_heard);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (under, due, least) = _at = _read();
    return TweenAnimationBuilder<double>(
      tween: Tween(end: due ? 1 : 0),
      duration: context.motion(Moves.quick),
      builder: (context, t, _) => _bar(context, math.max(t, least), under),
    );
  }

  Widget _bar(BuildContext context, double t, double under) {
    final h = context.hues, page = widget.page;
    final ink = Color.lerp(page.ink, h.ink, t)!;
    // At first there is only sky behind the buttons. Once the page scrolls it
    // can be anything, so they get a stronger fill.
    final fill = Color.lerp(
      Color.lerp(page.ink.withValues(alpha: .16), Hues.on(page.ink).withValues(alpha: .42), under),
      h.well,
      t,
    )!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: t < .5 ? page.ink.computeLuminance() > .5 : h.dark),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: t < 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: h.ground.withValues(alpha: t),
                  border: Border(
                    bottom: BorderSide(color: h.line.withValues(alpha: t)),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 14, 8),
            child: Row(
              children: [
                page.leading(context, fill, ink),
                const SizedBox(width: 12),
                Expanded(
                  child: t == 0 && page.trailing != null
                      ? MeHint(fill: page.ink)
                      : IgnorePointer(
                          child: ExcludeSemantics(
                            excluding: t < 1,
                            child: Opacity(
                              opacity: t,
                              child: Text(
                                page.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.heading.tint(h.ink),
                              ),
                            ),
                          ),
                        ),
                ),
                for (final a in page.actions) ...[
                  RoundButton(a.icon, label: a.label, onTap: a.onTap, fill: fill, ink: ink),
                  const SizedBox(width: 8),
                ],
                if (page.trailing != null) page.trailing!(context, fill, ink),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter(this.edge, this.ground);
  final SceneEdge edge;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, b = size.height;
    final p = Path();
    switch (edge) {
      case SceneEdge.lawn:
        p
          ..moveTo(0, b * .5)
          ..cubicTo(w * .18, b * .04, w * .38, b * .2, w * .55, b * .5)
          ..cubicTo(w * .72, b * .8, w * .88, b * .66, w, b * .3)
          ..lineTo(w, b)
          ..lineTo(0, b);
      case SceneEdge.flat:
        p.addRect(Rect.fromLTRB(0, b - 2, w, b));
      case SceneEdge.scallop:
        final n = math.max(8, (w / 34).round());
        final s = w / n;
        p.moveTo(0, b);
        p.lineTo(0, b * .3);
        for (var i = 0; i < n; i++) {
          p.arcToPoint(
            Offset(s * (i + 1), b * .3),
            radius: Radius.circular(s / 2),
            clockwise: false,
          );
        }
        p.lineTo(w, b);
      case SceneEdge.torn:
        final n = (w / 7).round();
        p
          ..moveTo(0, b)
          ..lineTo(0, b * .5);
        for (var i = 1; i <= n; i++) {
          p.lineTo(
            w * i / n,
            b * (.44 + .2 * math.sin(i * 1.7) * math.cos(i * .63) + (i.isEven ? .05 : -.05)),
          );
        }
        p.lineTo(w, b);
    }
    canvas.drawPath(p..close(), Paint()..color = ground);
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.edge != edge || old.ground != ground;
}
