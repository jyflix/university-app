import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../core/core.dart';

/// A page opened over the tabs that starts with a scene. The same manners as
/// [SceneHome], with a way back in place of the face.
class ScenePage extends StatefulWidget {
  const ScenePage({super.key, required this.title, required this.scene, required this.headline, required this.height, required this.children, this.actions = const [], this.ink = Colors.white, this.controller});

  /// Shown in the bar once the scene has scrolled away.
  final String title;
  /// Clips itself. What it paints below its box lies over the page.
  final Widget scene;
  final Widget headline;
  final double height;
  final List<Widget> children;
  final List<SceneAction> actions;
  final Color ink;
  final ScrollController? controller;

  /// Where the headline starts, from the top of the screen.
  static double headlineTop(BuildContext context) => MediaQuery.paddingOf(context).top + 66;

  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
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
    final height = widget.height;
    return Scaffold(
      backgroundColor: h.ground,
      body: Stack(children: [
        CustomScrollView(
          controller: _scroll,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: height,
                child: AnimatedBuilder(
                  animation: _scroll,
                  child: widget.scene,
                  builder: (context, scene) {
                    final pull = math.max(0.0, -_offset);
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned(left: 0, right: 0, top: -pull, height: height + pull, child: scene!),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        top: ScenePage.headlineTop(context),
                        child: Opacity(opacity: (1 - _offset / 170).clamp(0, 1), child: widget.headline),
                      ),
                    ]);
                  },
                ),
              ),
            ),
            SliverPadding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), sliver: SliverList.list(children: widget.children)),
            SliverToBoxAdapter(child: SizedBox(height: media.padding.bottom + 40)),
          ],
        ),
        AnimatedBuilder(
          animation: _scroll,
          builder: (context, _) {
            final t = ((_offset - (height - media.padding.top - 84)) / 24).clamp(0.0, 1.0);
            final ink = Color.lerp(widget.ink, h.ink, t)!;
            final chip = Color.lerp(widget.ink.withValues(alpha: .16), h.well, t)!;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayFor(onDark: t < .5 ? widget.ink.computeLuminance() > .5 : h.dark),
              child: DecoratedBox(
                decoration: BoxDecoration(color: h.ground.withValues(alpha: t), border: Border(bottom: BorderSide(color: h.line.withValues(alpha: t)))),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(14, media.padding.top + 8, 14, 8),
                  child: Row(children: [
                    RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).maybePop(), fill: chip, ink: ink),
                    const SizedBox(width: 12),
                    Expanded(child: Opacity(opacity: t, child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.heading.tint(h.ink)))),
                    for (final a in widget.actions) ...[
                      const SizedBox(width: 8),
                      RoundButton(a.icon, label: a.label, onTap: a.onTap, badge: a.badge, fill: chip, ink: ink),
                    ],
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
