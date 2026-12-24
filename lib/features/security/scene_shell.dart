import '../../core/core.dart';

/// A tab that can also be opened from a link. As a tab it carries the face and
/// the inbox, over the tabs it carries the way back.
class SceneShell extends StatelessWidget {
  const SceneShell({super.key, required this.title, required this.headline, required this.scene, required this.children, required this.height, this.edge = SceneEdge.lawn, this.controller});
  final String title;
  final SceneTitle headline;

  /// Paints the picture. `clear` is where the headline ends.
  final Widget Function(double clear) scene;
  final List<Widget> children;
  final double height;
  final SceneEdge edge;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final line = IgnorePointer(child: headline);
    final picture = scene(SceneTitle.clearOf(context, headline));
    if (ModalRoute.of(context)?.isFirst ?? true) {
      return SceneHome(title: title, height: height, ink: headline.ink, edge: edge, headline: line, scene: picture, controller: controller, children: children);
    }
    return ScenePage(title: title, height: height, ink: headline.ink, edge: edge, headline: line, scene: (_, _) => picture, controller: controller, children: children);
  }
}
