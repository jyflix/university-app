import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../../core/core.dart';

/// A pushed page that opens with a painted scene, the way every home does. The
/// back button sits where the avatar would be, and the scene gives way to a
/// small title bar as the page scrolls.
class ScenePage extends StatefulWidget {
  const ScenePage({super.key, required this.scene, required this.title, required this.headline, required this.children, this.footer, this.ink = Colors.white, this.height = 410, this.picture = 176, this.level = false});

  /// Fills the top of the page. It may handle its own gestures. `clear` is
  /// where the headline ends: the subject of the picture belongs below it.
  final Widget Function(BuildContext context, double clear) scene;

  /// Shown in the bar once the scene has scrolled away.
  final String title;
  final SceneTitle headline;
  final List<Widget> children;
  final Widget? footer;

  /// Colour of text and icons on the scene.
  final Color ink;
  final double height;

  /// Least room the picture gets below the headline.
  final double picture;

  /// Ends in a straight floor instead of a soft rise in the ground.
  final bool level;

  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bar = media.padding.top + 60;
    final clear = bar + 6 + _tall(context, media.size.width - 2 * Gap.page);
    // A long headline gets a taller scene rather than a smaller picture.
    final height = math.max(math.min(widget.height, math.max(media.size.height * .55, 330.0)), clear + widget.picture);
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(clear, height)),
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      builder: (context, at, _) => _page(context, bar, at.dx, at.dy),
    );
  }

  /// Height of the headline on this screen, measured the way it is drawn.
  double _tall(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    final title = widget.headline;
    double line(String text, TextStyle style, int lines) {
      final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: lines)..layout(maxWidth: width);
      final height = p.height;
      p.dispose();
      return height;
    }

    return (title.above == null ? 0 : line(title.above!, T.label.size(16), 1)) + 3 + line(title.line, T.hero.size(title.size), 3) + (title.below == null ? 0 : 6 + line(title.below!, T.body.size(16).weight(520), 2));
  }

  Widget _page(BuildContext context, double bar, double clear, double height) {
    final h = context.hues;
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: h.ground,
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            CustomScrollView(
              controller: _scroll,
              paintOrder: SliverPaintOrder.lastIsTop,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverToBoxAdapter(child: _stage(context, clear, height, bar)),
                SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: SliverList.list(children: widget.children)),
                SliverToBoxAdapter(child: SizedBox(height: widget.footer == null ? media.padding.bottom + 32 : 24)),
              ],
            ),
            AnimatedBuilder(animation: _scroll, builder: (context, _) => _bar(context, height, bar)),
          ]),
        ),
        if (widget.footer != null)
          DecoratedBox(
            decoration: BoxDecoration(color: h.ground, border: Border(top: BorderSide(color: h.line))),
            child: Padding(padding: EdgeInsets.fromLTRB(Gap.page, 12, Gap.page, math.max(14, media.padding.bottom)), child: widget.footer),
          ),
      ]),
    );
  }

  Widget _stage(BuildContext context, double clear, double height, double bar) => SizedBox(
        height: height,
        child: AnimatedBuilder(
          animation: _scroll,
          child: widget.scene(context, clear),
          builder: (context, scene) {
            final pull = math.max(0.0, -_offset);
            final slide = math.max(0.0, _offset) * .42;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: -pull, height: height + pull, child: ClipRect(child: Transform.translate(offset: Offset(0, slide), child: scene))),
              Positioned(
                left: Gap.page,
                right: Gap.page,
                top: bar + 6 + slide * .5,
                child: IgnorePointer(child: Opacity(opacity: (1 - _offset / 170).clamp(0, 1), child: widget.headline)),
              ),
              if (!widget.level) Positioned(left: 0, right: 0, bottom: -1, height: 34, child: IgnorePointer(child: CustomPaint(painter: _LawnPainter(context.hues.ground)))),
            ]);
          },
        ),
      );

  Widget _bar(BuildContext context, double height, double bar) {
    final h = context.hues;
    final t = ((_offset - (height - bar - 24)) / 24).clamp(0.0, 1.0);
    final dark = t < .5 ? widget.ink.computeLuminance() > .5 : h.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: dark),
      child: DecoratedBox(
        decoration: BoxDecoration(color: h.ground.withValues(alpha: t), border: Border(bottom: BorderSide(color: h.line.withValues(alpha: t)))),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, MediaQuery.paddingOf(context).top + 8, 14, 8),
          child: Row(children: [
            RoundButton(
              Icons.arrow_back_rounded,
              label: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
              fill: Color.lerp(widget.ink.withValues(alpha: .14), h.ground, t),
              ink: Color.lerp(widget.ink, h.ink, t),
            ),
            const SizedBox(width: 10),
            Expanded(child: ExcludeSemantics(excluding: t < 1, child: Opacity(opacity: t, child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.heading.tint(h.ink))))),
          ]),
        ),
      ),
    );
  }
}

class _LawnPainter extends CustomPainter {
  _LawnPainter(this.ground);
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, b = size.height;
    canvas.drawPath(
        Path()
          ..moveTo(0, b * .4)
          ..cubicTo(w * .22, b * .86, w * .4, b * .7, w * .6, b * .36)
          ..cubicTo(w * .76, b * .1, w * .9, b * .2, w, b * .5)
          ..lineTo(w, b)
          ..lineTo(0, b)
          ..close(),
        Paint()..color = ground);
  }

  @override
  bool shouldRepaint(_LawnPainter old) => old.ground != ground;
}

/// The light inside a room: as painted by day, lamp-lit at night.
@immutable
class RoomLight {
  const RoomLight({required this.night});
  factory RoomLight.of(BuildContext context) => RoomLight(night: context.hues.dark);
  final bool night;

  /// Things you can touch.
  Color on(Color color) => night ? Color.lerp(color, const Color(0xFF1B1440), .34)! : color;

  /// Walls and floors, which fall back into the dark.
  Color wall(Color color) => night ? Color.lerp(color, const Color(0xFF1A1438), .76)! : color;

  /// Text that reads on the upper wall.
  Color get ink => night ? const Color(0xFFFFF4E2) : Hues.slipInk;

  @override
  bool operator ==(Object other) => other is RoomLight && other.night == night;

  @override
  int get hashCode => night.hashCode;
}
