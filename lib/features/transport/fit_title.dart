import '../../core/core.dart';

/// Headlines a driver can read at arm's length: the largest that still leaves
/// [room] pixels for the picture in a scene of [height].
SceneTitle fitTitle(BuildContext context, {required double height, required double room, required SceneTitle Function(double size) of}) {
  for (final size in const <double>[44, 38, 33]) {
    final title = of(size);
    if (height - 36 - SceneTitle.clearOf(context, title) > room) return title;
  }
  return of(28);
}
