import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart' show OverScrollHeaderStretchConfiguration;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/glide.dart';
import '../motion/motion.dart';
import 'buttons.dart';
import 'even_text.dart';
import 'inbox_bell.dart';
import 'me_button.dart';
import 'page_scroll.dart';
import 'settles.dart';

/// The usual page without a scene. The title starts wide and large, tightens as
/// you scroll, and stretches when you pull the page down. Opened over the tabs
/// it has a back button. Used as a tab it has your face there instead, and the
/// inbox on the right.
class CampusPage extends StatelessWidget {
  const CampusPage({
    super.key,
    required this.title,
    this.lead,
    this.actions = const [],
    this.children = const [],
    this.slivers,
    this.footer,
    this.controller,
    this.ground,
    this.gutter = Gap.page,
    this.onBack,
    this.front = false,
  });

  final String title;

  /// One sentence under the title, when the title is not enough.
  final String? lead;

  /// Usually one or two [RoundButton]s.
  final List<Widget> actions;

  /// The page, top to bottom, with side margins added.
  final List<Widget> children;

  /// Instead of [children], for long lists. Add your own margins.
  final List<Widget>? slivers;

  /// Stays at the bottom, for the main action.
  final Widget? footer;
  final ScrollController? controller;
  final Color? ground;
  final double gutter;

  /// Replaces the normal back action.
  final VoidCallback? onBack;

  /// Whether this is the page shown before anybody has signed in. It has neither
  /// a back button nor a face.
  final bool front;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final back = ground ?? h.ground;
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(16) / 16;
    final leave =
        onBack ??
        (ModalRoute.canPopOf(context) ?? false ? () => Navigator.of(context).maybePop() : null);
    final bar = _TitleBar(
      title: title,
      actions: [
        ...actions,
        if (leave == null && !front)
          InboxBell(fill: ground == null ? null : Color.lerp(back, h.ink, .12)),
      ],
      top: media.padding.top,
      scale: scale,
      ground: back,
      onBack: leave,
      front: front,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: back.computeLuminance() < .3),
      child: Scaffold(
        backgroundColor: back,
        body: Column(
          children: [
            Expanded(
              child: Settles(
                to: bar.maxExtent - bar.minExtent,
                child: _Scrolls(
                  controller: controller,
                  slivers: [
                    SliverPersistentHeader(pinned: true, delegate: bar),
                    if (lead != null)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
                        sliver: SliverToBoxAdapter(
                          child: EvenText(lead!, style: T.body.size(16).tint(h.inkSoft)),
                        ),
                      ),
                    if (slivers != null)
                      ...slivers!
                    else
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: gutter),
                        sliver: GlideList(children: children),
                      ),
                    _Foot(
                      footer == null ? media.padding.bottom + 32 : 24,
                      least: bar.maxExtent - bar.minExtent,
                    ),
                  ],
                ),
              ),
            ),
            if (footer != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: back,
                  border: Border(top: BorderSide(color: h.line)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    12,
                    gutter,
                    math.max(14, media.padding.bottom),
                  ),
                  child: footer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The part of a page that scrolls. It uses [controller], or one of its own when
/// that is null.
class _Scrolls extends StatefulWidget {
  const _Scrolls({required this.controller, required this.slivers});
  final ScrollController? controller;
  final List<Widget> slivers;

  @override
  State<_Scrolls> createState() => _ScrollsState();
}

class _ScrollsState extends State<_Scrolls> {
  late final _own = PageScroll();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: widget.controller ?? _own,
    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: widget.slivers,
  );
}

/// The room under a page. If the page scrolls only a little, the room grows until
/// it scrolls by [least], or the title would stop between large and small.
class _Foot extends StatelessWidget {
  const _Foot(this.height, {required this.least});
  final double height;
  final double least;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      final over = c.precedingScrollExtent + height - c.viewportMainAxisExtent;
      return SliverToBoxAdapter(
        child: SizedBox(height: over > 0 && over < least ? height + least - over : height),
      );
    },
  );
}

class _TitleBar extends SliverPersistentHeaderDelegate {
  _TitleBar({
    required this.title,
    required this.actions,
    required this.top,
    required this.scale,
    required this.ground,
    required this.onBack,
    required this.front,
  });
  final String title;
  final List<Widget> actions;
  final double top;
  final double scale;
  final Color ground;
  final VoidCallback? onBack;
  final bool front;

  /// Whether the page is a tab. It has nowhere to go back to, so the title stands
  /// beside the face, on one line with the actions, as in the bar of a scene.
  bool get _root => onBack == null && !front;

  double get _bar => (_root ? 60 : 56) + 10 * (scale - 1);

  @override
  double get minExtent => top + _bar;
  @override
  double get maxExtent =>
      top + (_root ? math.max(_bar, 20 + 48 * scale) : (front ? 24 : _bar) + 52 * scale);

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => LayoutBuilder(
    builder: (context, box) {
      final closed = (shrink / (maxExtent - minExtent)).clamp(0.0, 1.0),
          pulled = math.max(0.0, box.maxHeight - maxExtent);
      if (onBack != null) return _at(context, Curves.easeInOut.transform(closed), pulled);
      // The title has only a short way between large and small here, so it does
      // not follow the finger but changes by itself halfway.
      return TweenAnimationBuilder<double>(
        tween: Tween(end: closed > .5 ? 1 : 0),
        duration: context.motion(Moves.quick),
        builder: (context, t, _) => _at(context, t, pulled),
      );
    },
  );

  Widget _at(BuildContext context, double t, double pulled) {
    final h = context.hues;
    final size = lerpDouble(32, 19, t)! + math.min(7, pulled * .05);
    // The title moves to the right early, so it is clear of the back button by
    // the time it reaches that line.
    final left = _root
        ? 72.0
        : lerpDouble(
            Gap.page,
            front ? Gap.page : 66,
            Curves.easeOut.transform((t / .45).clamp(0, 1)),
          )!;
    final buttons = 16 + actions.length * 52.0;
    final right = _root ? buttons : lerpDouble(Gap.page, buttons, t)!;
    final align = _root ? Alignment.centerLeft : Alignment.bottomLeft;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ground,
        border: Border(
          bottom: BorderSide(color: h.line.withValues(alpha: t)),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: left,
            right: right,
            top: _root ? top + 8 : null,
            height: _root ? 44 : null,
            bottom: _root ? null : lerpDouble(8, (_bar - 19 * 1.12 * scale) / 2, t),
            child: AnimatedSwitcher(
              duration: context.motion(Moves.brisk),
              // The old title is gone before the new one comes.
              switchInCurve: const Interval(.5, 1),
              switchOutCurve: const Interval(.5, 1),
              layoutBuilder: (now, was) => Stack(alignment: align, children: [...was, ?now]),
              child: FittedBox(
                key: ValueKey(title),
                fit: BoxFit.scaleDown,
                alignment: align,
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: T
                        .style(
                          size,
                          lerpDouble(740, 680, t)!,
                          width: (lerpDouble(110, 103, t)! + pulled * .12).clamp(75, 125),
                          height: 1.12,
                          track: lerpDouble(-.6, -.1, t)!,
                        )
                        .tint(h.ink),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: _root ? 16 : 14,
            right: 14,
            top: top + (_root ? 8 : (_bar - 44) / 2),
            child: Row(
              children: [
                if (_root)
                  const MeButton()
                else if (!front)
                  RoundButton(
                    Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: onBack,
                    fill: Colors.transparent,
                  ),
                const Spacer(),
                for (final a in actions) Padding(padding: const EdgeInsets.only(left: 8), child: a),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_TitleBar old) => true;
}
