import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/link.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import '../motion/stretch.dart';
import 'buttons.dart';
import 'inbox_bell.dart';
import 'links.dart';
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

/// The first page of a role: a living scene on top that shows real things
/// happening, then a short list. The scene moves slower than the list,
/// stretches when pulled, and gives way to a small title bar. Opened from a
/// link over the tabs, the same page carries a way back in place of the face.
class SceneHome extends StatelessWidget {
  const SceneHome({
    super.key,
    required this.scene,
    required this.title,
    required this.children,
    this.headline,
    this.height = 420,
    this.share = _share,
    this.picture = _picture,
    this.overlap = 0,
    this.ink = Colors.white,
    this.edge = SceneEdge.lawn,
    this.actions = const [],
    this.controller,
  });

  /// Fills the top of the screen, behind the status bar. It may handle its own
  /// gestures. Its height is that of [heightOf], more while the page is pulled
  /// down.
  final Widget scene;

  /// Usually a [SceneTitle], placed under the avatar.
  final Widget? headline;

  /// Name of the page, shown in the bar once the scene has scrolled away.
  final String title;
  final List<Widget> children;

  /// Height of the scene on a normal phone. It shrinks on short screens.
  final double height;

  /// The most of the screen the scene may take.
  final double share;

  /// Least room the picture gets below the headline. A long headline makes the
  /// scene taller rather than the picture smaller.
  final double picture;

  /// How far the first child rides up over the scene.
  final double overlap;

  /// Colour of text and icons on the scene.
  final Color ink;
  final SceneEdge edge;

  /// [SceneAction]s before the inbox.
  final List<SceneAction> actions;
  final ScrollController? controller;

  static const _share = .54, _picture = 176.0;

  /// The scene height that will be used on this screen, for painters that need
  /// it before layout.
  static double heightOf(BuildContext context, {double height = 420, double share = _share, double picture = _picture, Widget? headline}) {
    final tall = math.min(height, math.max(MediaQuery.sizeOf(context).height * share, 300.0));
    return headline == null ? tall : math.max(tall, SceneTitle.clearOf(context, headline) + picture);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final over = ModalRoute.canPopOf(context) ?? false;
    final page = TweenAnimationBuilder<double>(
      tween: Tween(end: heightOf(context, height: height, share: share, picture: picture, headline: headline)),
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      builder: (context, height, _) => _SceneFrame(
        scene: scene,
        headline: headline,
        title: title,
        height: height,
        overlap: overlap,
        ink: ink,
        edge: edge,
        actions: actions,
        controller: controller,
        leading: over
            ? _back
            : (context, _, _) => Press(
                  onTap: () => context.openLink(const AppLink(LinkKind.card)),
                  give: .9,
                  label: '${context.me.styled}, your campus card',
                  child: FaceAvatar.of(context.me, size: 44),
                ),
        trailing: over ? null : (_, fill, ink) => InboxBell(fill: fill, ink: ink),
        children: children,
      ),
    );
    return over ? Scaffold(backgroundColor: h.ground, body: page) : ColoredBox(color: h.ground, child: page);
  }
}

Widget _back(BuildContext context, Color fill, Color ink) => RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).maybePop(), fill: fill, ink: ink);

/// A page opened over the tabs that starts with a scene. The same manners as
/// [SceneHome], with a way back in place of the face.
class ScenePage extends StatelessWidget {
  const ScenePage({
    super.key,
    required this.title,
    required this.headline,
    required this.scene,
    required this.children,
    this.height = 410,
    this.share = SceneHome._share,
    this.picture = SceneHome._picture,
    this.ink = Colors.white,
    this.edge = SceneEdge.lawn,
    this.spill = false,
    this.actions = const [],
    this.footer,
    this.controller,
  });

  /// Shown in the bar once the scene has scrolled away.
  final String title;

  /// Usually a [SceneTitle].
  final Widget headline;

  /// Paints the picture. `clear` is where the headline ends, so the subject
  /// belongs below it.
  final Widget Function(BuildContext context, double clear) scene;
  final List<Widget> children;
  final double height;

  /// The most of the screen the scene may take.
  final double share;

  /// Least room the picture gets below the headline. A long headline makes the
  /// scene taller rather than the picture smaller.
  final double picture;
  final Color ink;
  final SceneEdge edge;

  /// Lets the scene paint over the page below it, for things that are pulled out
  /// of the picture. It then scrolls with the page and clips itself.
  final bool spill;
  final List<SceneAction> actions;

  /// Stays at the bottom, for the main action.
  final Widget? footer;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final clear = SceneTitle.clearOf(context, headline);
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(clear, SceneHome.heightOf(context, height: height, share: share, picture: picture, headline: headline))),
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      builder: (context, at, _) => Scaffold(
        backgroundColor: h.ground,
        body: Column(children: [
          Expanded(
            child: _SceneFrame(
              scene: scene(context, at.dx),
              headline: headline,
              title: title,
              height: at.dy,
              ink: ink,
              edge: edge,
              spill: spill,
              actions: actions,
              controller: controller,
              padBottom: footer == null,
              leading: _back,
              children: children,
            ),
          ),
          if (footer != null)
            DecoratedBox(
              decoration: BoxDecoration(color: h.ground, border: Border(top: BorderSide(color: h.line))),
              child: Padding(padding: EdgeInsets.fromLTRB(Gap.page, 12, Gap.page, math.max(14, MediaQuery.paddingOf(context).bottom)), child: footer),
            ),
        ]),
      ),
    );
  }
}

/// An extra round button in the top bar of a scene.
class SceneAction {
  const SceneAction(this.icon, this.label, this.onTap, {this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
}

/// What [SceneHome] and [ScenePage] share: the picture, the list under it, and
/// the bar that takes over once the picture has gone.
class _SceneFrame extends StatefulWidget {
  const _SceneFrame({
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

  static double bar(BuildContext context) => MediaQuery.paddingOf(context).top + 60;

  @override
  State<_SceneFrame> createState() => _SceneFrameState();
}

class _SceneFrameState extends State<_SceneFrame> {
  late final _own = ScrollController();
  ScrollController get _scroll => widget.controller ?? _own;

  /// Keeps what the headline is doing while the mask over it comes and goes.
  final _headline = GlobalKey();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  /// The last stretch before the picture is gone, over which the bar comes in.
  static const _fading = 24.0;

  /// How far the page scrolls until the picture is gone.
  double _gone(BuildContext context) => widget.height - widget.overlap - _SceneFrame.bar(context);

  @override
  Widget build(BuildContext context) => Stack(children: [
        Settles(
          from: _gone(context) - _fading,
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
                sliver: SliverList.list(children: widget.children),
              ),
              SliverToBoxAdapter(child: SizedBox(height: widget.padBottom ? MediaQuery.paddingOf(context).bottom + 40 : 24)),
            ],
          ),
        ),
        AnimatedBuilder(animation: _scroll, builder: (context, _) => _bar(context)),
      ]);

  Widget _picture(BuildContext context) {
    final height = widget.height;
    return SizedBox(
      height: height - widget.overlap,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: height,
        maxHeight: height,
        child: AnimatedBuilder(
          animation: _scroll,
          child: widget.scene,
          builder: (context, scene) {
            final pull = math.max(0.0, -_offset);
            final slide = widget.spill ? 0.0 : math.max(0.0, _offset) * .42;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                right: 0,
                top: -pull,
                height: height + pull,
                child: widget.spill ? scene! : ClipRect(child: Transform.translate(offset: Offset(0, slide), child: scene)),
              ),
              if (widget.headline != null)
                Positioned(
                  left: Gap.page,
                  right: Gap.page,
                  top: SceneTitle.topOf(context) + slide * .5,
                  child: _underBar(_offset - slide * .5, widget.headline!),
                ),
              Positioned(left: 0, right: 0, bottom: -1, height: 36, child: IgnorePointer(child: CustomPaint(painter: _EdgePainter(widget.edge, context.hues.ground)))),
            ]);
          },
        ),
      ),
    );
  }

  /// The headline has gone up by [up]. What has reached the row with the face
  /// fades, so the two never cover each other.
  Widget _underBar(double up, Widget headline) {
    final line = KeyedSubtree(key: _headline, child: headline);
    if (up <= 0) return line;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => ui.Gradient.linear(Offset(0, up - 6), Offset(0, up + 14), const [Color(0x00000000), Color(0xFF000000)]),
      child: line,
    );
  }

  Widget _bar(BuildContext context) {
    final h = context.hues;
    final t = ((_offset - _gone(context) + _fading) / _fading).clamp(0.0, 1.0);
    final ink = Color.lerp(widget.ink, h.ink, t)!;
    final fill = Color.lerp(widget.ink.withValues(alpha: .16), h.well, t)!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: t < .5 ? widget.ink.computeLuminance() > .5 : h.dark),
      child: Stack(children: [
        Positioned.fill(
          child: IgnorePointer(
            ignoring: t < 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: h.ground.withValues(alpha: t),
                border: Border(bottom: BorderSide(color: h.line.withValues(alpha: t))),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 14, 8),
          child: Row(children: [
            widget.leading(context, fill, ink),
            const SizedBox(width: 12),
            Expanded(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  excluding: t < 1,
                  child: Opacity(
                    opacity: t,
                    child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.heading.tint(h.ink)),
                  ),
                ),
              ),
            ),
            for (final a in widget.actions) ...[
              RoundButton(a.icon, label: a.label, onTap: a.onTap, badge: a.badge, fill: fill, ink: ink),
              const SizedBox(width: 8),
            ],
            if (widget.trailing != null) widget.trailing!(context, fill, ink),
          ]),
        ),
      ]),
    );
  }
}

/// The large line on a scene, with a small line above and below. Touches go
/// through it to the picture.
class SceneTitle extends StatelessWidget {
  const SceneTitle(this.line, {super.key, this.above, this.below, required this.ink, this.size = 34, this.oneLine = false});
  final String line;
  final String? above;
  final String? below;
  final Color ink;
  final double size;

  /// Writes [line] smaller rather than break it, where the picture starts right
  /// below.
  final bool oneLine;

  // Already large, and the picture below needs its room.
  static const _grow = 1.15;
  TextStyle get _aboveStyle => T.label.size(16);
  TextStyle get _belowStyle => T.body.size(16).weight(520);
  TextStyle _lineStyle(BuildContext context) {
    if (!oneLine) return T.hero.size(size);
    final p = _lay(context, line, T.hero.size(size), 1, double.infinity);
    final room = _widthIn(context) - 4, wide = p.width;
    p.dispose();
    return T.hero.size(wide <= room ? size : math.max(21, size * room / wide));
  }

  static double _widthIn(BuildContext context) => MediaQuery.sizeOf(context).width - 2 * Gap.page;

  static TextPainter _lay(BuildContext context, String text, TextStyle style, int lines, double width) =>
      TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _grow), maxLines: lines)..layout(maxWidth: width);

  /// Where a headline starts on a scene, measured from the top of the screen.
  static double topOf(BuildContext context) => _SceneFrame.bar(context) + 6;

  /// Where [headline] ends on a scene, measured from the top of the screen.
  /// The subject of the picture belongs below this line.
  static double clearOf(BuildContext context, Widget headline) =>
      topOf(context) +
      switch (headline) {
        final SceneTitle title => title._heightIn(context),
        SceneHeadline(:final like) => like._heightIn(context),
        _ => 86,
      };

  double _heightIn(BuildContext context) {
    double tall(String text, TextStyle style, int lines) {
      final p = _lay(context, text, style, lines, _widthIn(context));
      final height = p.height;
      p.dispose();
      return height;
    }

    return (above == null ? 0 : tall(above!, _aboveStyle, 1)) + 3 + tall(line, _lineStyle(context), 3) + (below == null ? 0 : 6 + tall(below!, _belowStyle, 2));
  }

  @override
  Widget build(BuildContext context) {
    final style = _lineStyle(context).tint(ink);
    // Dark letters need all their ink where the evening sky is darker.
    final soft = ink.computeLuminance() > .3 ? ink.withValues(alpha: .87) : ink;
    return IgnorePointer(
      child: Semantics(
        header: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _grow,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (above != null) Text(above!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _aboveStyle.tint(soft)),
            const SizedBox(height: 3),
            StretchText(line, style: style),
            if (below != null) ...[
              const SizedBox(height: 6),
              Text(below!, maxLines: 2, overflow: TextOverflow.ellipsis, style: _belowStyle.tint(soft)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A headline that does more than a [SceneTitle], such as fade or count, and
/// takes about the room of one.
class SceneHeadline extends StatelessWidget {
  const SceneHeadline({super.key, required this.like, required this.child});

  /// Measured in its place, see [SceneTitle.clearOf].
  final SceneTitle like;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(child: child);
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
          p.arcToPoint(Offset(s * (i + 1), b * .3), radius: Radius.circular(s / 2), clockwise: false);
        }
        p.lineTo(w, b);
      case SceneEdge.torn:
        final n = (w / 7).round();
        p
          ..moveTo(0, b)
          ..lineTo(0, b * .5);
        for (var i = 1; i <= n; i++) {
          p.lineTo(w * i / n, b * (.44 + .2 * math.sin(i * 1.7) * math.cos(i * .63) + (i.isEven ? .05 : -.05)));
        }
        p.lineTo(w, b);
    }
    canvas.drawPath(p..close(), Paint()..color = ground);
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.edge != edge || old.ground != ground;
}
