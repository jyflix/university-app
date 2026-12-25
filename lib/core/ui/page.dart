import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart' show OverScrollHeaderStretchConfiguration;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import 'buttons.dart';
import 'inbox_bell.dart';
import 'settles.dart';

/// A page opened over the tabs. The title starts wide and large, tightens as
/// you scroll, and stretches when you pull the page down. As a tab it carries
/// the inbox in place of the way back.
class CampusPage extends StatelessWidget {
  const CampusPage({super.key, required this.title, this.lead, this.actions = const [], this.children = const [], this.slivers, this.footer, this.controller, this.ground, this.gutter = Gap.page, this.onBack});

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

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final back = ground ?? h.ground;
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(16) / 16;
    final leave = onBack ?? (ModalRoute.canPopOf(context) ?? false ? () => Navigator.of(context).maybePop() : null);
    final bar = _TitleBar(title: title, actions: [...actions, if (leave == null) InboxBell(fill: ground == null ? null : Color.lerp(back, h.ink, .12))], top: media.padding.top, scale: scale, ground: back, onBack: leave);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: back.computeLuminance() < .3),
      child: Scaffold(
        backgroundColor: back,
        body: Column(children: [
          Expanded(
            child: Settles(
              to: bar.maxExtent - bar.minExtent,
              child: CustomScrollView(
                controller: controller,
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPersistentHeader(pinned: true, delegate: bar),
                  if (lead != null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
                      sliver: SliverToBoxAdapter(child: Text(lead!, style: T.body.size(16).tint(h.inkSoft))),
                    ),
                  if (slivers != null) ...slivers! else SliverPadding(padding: EdgeInsets.symmetric(horizontal: gutter), sliver: SliverList.list(children: children)),
                  SliverToBoxAdapter(child: SizedBox(height: footer == null ? media.padding.bottom + 32 : 24)),
                ],
              ),
            ),
          ),
          if (footer != null)
            DecoratedBox(
              decoration: BoxDecoration(color: back, border: Border(top: BorderSide(color: h.line))),
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 12, gutter, math.max(14, media.padding.bottom)),
                child: footer,
              ),
            ),
        ]),
      ),
    );
  }
}

class _TitleBar extends SliverPersistentHeaderDelegate {
  _TitleBar({required this.title, required this.actions, required this.top, required this.scale, required this.ground, required this.onBack});
  final String title;
  final List<Widget> actions;
  final double top;
  final double scale;
  final Color ground;
  final VoidCallback? onBack;

  double get _bar => 56 + 10 * (scale - 1);

  /// Tab pages have nowhere to go back to, so the title takes the bar's place
  /// and shares its line with the actions.
  bool get _root => onBack == null;

  @override
  double get minExtent => top + _bar;
  @override
  double get maxExtent => top + (_root ? math.max(_bar, 20 + 48 * scale) : _bar + 52 * scale);

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration => OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => LayoutBuilder(builder: (context, box) {
        final h = context.hues;
        final t = Curves.easeInOut.transform((shrink / (maxExtent - minExtent)).clamp(0, 1));
        final pulled = math.max(0.0, box.maxHeight - maxExtent);
        final size = lerpDouble(32, 18.5, t)! + math.min(7, pulled * .05);
        // Out of the way of the back button by the time it reaches its line.
        final left = lerpDouble(Gap.page, onBack == null ? Gap.page : 66, Curves.easeOut.transform((t / .45).clamp(0, 1)))!;
        final buttons = 16 + actions.length * 52.0;
        final right = _root ? buttons : lerpDouble(Gap.page, buttons, t)!;
        return DecoratedBox(
          decoration: BoxDecoration(color: ground, border: Border(bottom: BorderSide(color: h.line.withValues(alpha: t)))),
          child: Stack(children: [
            Positioned(
              left: left,
              right: right,
              bottom: lerpDouble(8, (_bar - 18.5 * 1.12 * scale) / 2, t),
              child: AnimatedSwitcher(
                duration: context.motion(Moves.brisk),
                switchInCurve: const Interval(.4, 1),
                switchOutCurve: const Interval(.4, 1),
                layoutBuilder: (now, was) => Stack(alignment: Alignment.bottomLeft, children: [...was, ?now]),
                child: FittedBox(
                  key: ValueKey(title),
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Semantics(
                    header: true,
                    child: Text(title, maxLines: 1, style: T.style(size, lerpDouble(740, 670, t)!, width: (lerpDouble(110, 98, t)! + pulled * .12).clamp(75, 125), height: 1.12, track: lerpDouble(-.6, 0, t)!).tint(h.ink)),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              top: top + (_bar - 44) / 2,
              child: Row(children: [
                if (onBack != null) RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: onBack, fill: Colors.transparent),
                const Spacer(),
                for (final a in actions) Padding(padding: const EdgeInsets.only(left: 8), child: a),
              ]),
            ),
          ]),
        );
      });

  @override
  bool shouldRebuild(_TitleBar old) => true;
}
