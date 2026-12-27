import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../motion/motion.dart';
import 'buttons.dart';
import 'inbox_bell.dart';
import 'me_button.dart';
import 'scene_frame.dart';
import 'scene_title.dart';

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
  static double heightOf(
    BuildContext context, {
    double height = 420,
    double share = _share,
    double picture = _picture,
    Widget? headline,
  }) {
    final tall = math.min(height, math.max(MediaQuery.sizeOf(context).height * share, 300.0));
    return headline == null
        ? tall
        : math.max(tall, SceneTitle.clearOf(context, headline) + picture);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final over = ModalRoute.canPopOf(context) ?? false;
    final page = TweenAnimationBuilder<double>(
      tween: Tween(
        end: heightOf(context, height: height, share: share, picture: picture, headline: headline),
      ),
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      builder: (context, height, _) => SceneFrame(
        scene: scene,
        headline: headline,
        title: title,
        height: height,
        overlap: overlap,
        ink: ink,
        edge: edge,
        actions: actions,
        controller: controller,
        leading: over ? _back : (_, _, _) => const MeButton(),
        trailing: over ? null : (_, fill, ink) => InboxBell(fill: fill, ink: ink),
        children: children,
      ),
    );
    return over
        ? Scaffold(backgroundColor: h.ground, body: page)
        : ColoredBox(color: h.ground, child: page);
  }
}

Widget _back(BuildContext context, Color fill, Color ink) => RoundButton(
  Icons.arrow_back_rounded,
  label: 'Back',
  onTap: () => Navigator.of(context).maybePop(),
  fill: fill,
  ink: ink,
);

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
      tween: Tween(
        end: Offset(
          clear,
          SceneHome.heightOf(
            context,
            height: height,
            share: share,
            picture: picture,
            headline: headline,
          ),
        ),
      ),
      duration: context.motion(Moves.brisk),
      curve: Moves.ease,
      builder: (context, at, _) => Scaffold(
        backgroundColor: h.ground,
        body: Column(
          children: [
            Expanded(
              child: SceneFrame(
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
                decoration: BoxDecoration(
                  color: h.ground,
                  border: Border(top: BorderSide(color: h.line)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    Gap.page,
                    12,
                    Gap.page,
                    math.max(14, MediaQuery.paddingOf(context).bottom),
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
