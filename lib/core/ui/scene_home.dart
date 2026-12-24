import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/inbox.dart';
import '../campus/link.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/press.dart';
import '../motion/stretch.dart';
import 'buttons.dart';
import 'links.dart';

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
/// stretches when pulled, and gives way to a small title bar.
class SceneHome extends StatefulWidget {
  const SceneHome({
    super.key,
    required this.scene,
    required this.title,
    required this.children,
    this.headline,
    this.height = 420,
    this.overlap = 0,
    this.ink = Colors.white,
    this.edge = SceneEdge.lawn,
    this.actions = const [],
    this.controller,
  });

  /// Fills the top of the screen, behind the status bar. It may handle its own
  /// gestures. Its height is [height], more while the page is pulled down.
  final Widget scene;

  /// Usually a [SceneTitle], placed under the avatar.
  final Widget? headline;

  /// Name of the page, shown in the bar once the scene has scrolled away.
  final String title;
  final List<Widget> children;

  /// Height of the scene on a normal phone. It shrinks on short screens.
  final double height;

  /// How far the first child rides up over the scene.
  final double overlap;

  /// Colour of text and icons on the scene.
  final Color ink;
  final SceneEdge edge;

  /// [SceneAction]s before the inbox.
  final List<SceneAction> actions;
  final ScrollController? controller;

  /// The scene height that will be used on this screen, for painters that need
  /// it before layout.
  static double heightOf(BuildContext context, [double height = 420]) {
    final size = MediaQuery.sizeOf(context);
    return math.min(height, math.max(size.height * .54, 300));
  }

  @override
  State<SceneHome> createState() => _SceneHomeState();
}

/// An extra round button in the top bar of a [SceneHome].
class SceneAction {
  const SceneAction(this.icon, this.label, this.onTap, {this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
}

class _SceneHomeState extends State<SceneHome> {
  late final _own = ScrollController();
  ScrollController get _scroll => widget.controller ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final media = MediaQuery.of(context);
    final height = SceneHome.heightOf(context, widget.height);
    final bar = media.padding.top + 60;
    return ColoredBox(
      color: h.ground,
      child: Stack(children: [
        CustomScrollView(
          controller: _scroll,
          paintOrder: SliverPaintOrder.lastIsTop,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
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
                      final slide = math.max(0.0, _offset) * .42;
                      return Stack(clipBehavior: Clip.none, children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: -pull,
                          height: height + pull,
                          child: ClipRect(child: Transform.translate(offset: Offset(0, slide), child: scene)),
                        ),
                        if (widget.headline != null)
                          Positioned(
                            left: Gap.page,
                            right: Gap.page,
                            top: bar + 6 + slide * .5,
                            child: Opacity(opacity: (1 - _offset / 170).clamp(0, 1), child: widget.headline),
                          ),
                        Positioned(left: 0, right: 0, bottom: -1, height: 36, child: IgnorePointer(child: CustomPaint(painter: _EdgePainter(widget.edge, h.ground)))),
                      ]);
                    },
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              sliver: SliverList.list(children: widget.children),
            ),
            SliverToBoxAdapter(child: SizedBox(height: media.padding.bottom + 40)),
          ],
        ),
        AnimatedBuilder(
          animation: _scroll,
          builder: (context, _) {
            final t = ((_offset - (height - widget.overlap - bar - 24)) / 24).clamp(0.0, 1.0);
            final ink = Color.lerp(widget.ink, h.ink, t)!;
            final chip = Color.lerp(widget.ink.withValues(alpha: .16), h.well, t)!;
            final dark = t < .5 ? widget.ink.computeLuminance() > .5 : h.dark;
            final me = context.watch<InboxStore>();
            final person = context.me;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayFor(onDark: dark),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: h.ground.withValues(alpha: t),
                  border: Border(bottom: BorderSide(color: h.line.withValues(alpha: t))),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, media.padding.top + 8, 14, 8),
                  child: Row(children: [
                    Press(
                      onTap: () => context.openLink(const AppLink(LinkKind.card)),
                      give: .9,
                      label: '${person.styled}, your campus card',
                      child: FaceAvatar.of(person, size: 44),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Opacity(
                        opacity: t,
                        child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.heading.tint(h.ink)),
                      ),
                    ),
                    for (final a in widget.actions) ...[
                      RoundButton(a.icon, label: a.label, onTap: a.onTap, badge: a.badge, fill: chip, ink: ink),
                      const SizedBox(width: 8),
                    ],
                    RoundButton(Icons.notifications_rounded, label: 'Inbox', badge: me.unread(person.id), onTap: () => context.openLink(const AppLink(LinkKind.inbox)), fill: chip, ink: ink),
                  ]),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }
}

/// The large line on a scene, with a small line above and below.
class SceneTitle extends StatelessWidget {
  const SceneTitle(this.line, {super.key, this.above, this.below, required this.ink, this.size = 34});
  final String line;
  final String? above;
  final String? below;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        // Already large, and the picture below needs its room.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (above != null) Text(above!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label.size(16).tint(ink.withValues(alpha: .86))),
            const SizedBox(height: 3),
            StretchText(line, style: T.hero.size(size).tint(ink)),
            if (below != null) ...[
              const SizedBox(height: 6),
              Text(below!, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body.size(16).weight(520).tint(ink.withValues(alpha: .88))),
            ],
          ]),
        ),
      );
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
