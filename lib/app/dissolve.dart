import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../core/core.dart';

/// Fades over to a new look when the day turns to night, or the other way.
///
/// The old look stays on top as a still picture and melts away. The theme's
/// own fade would instead build every page and tab again on each of its
/// frames, which no phone keeps up with.
class Dissolve extends StatefulWidget {
  const Dissolve({super.key, required this.look, required this.child});
  final Brightness look;
  final Widget child;

  @override
  State<Dissolve> createState() => _DissolveState();
}

class _DissolveState extends State<Dissolve> with SingleTickerProviderStateMixin {
  final _shown = GlobalKey();
  late final _c = AnimationController(vsync: this, duration: Moves.brisk);
  late final _left = Tween<double>(
    begin: 1,
    end: 0,
  ).chain(CurveTween(curve: Curves.easeInOut)).animate(_c);
  ui.Image? _before;

  @override
  void didUpdateWidget(Dissolve old) {
    super.didUpdateWidget(old);
    if (old.look == widget.look || context.calm) return;
    _before?.dispose();
    _before = (_shown.currentContext?.findRenderObject() as _RenderStill?)?.still(
      MediaQuery.devicePixelRatioOf(context),
    );
    _c.forward(from: 0).whenComplete(() => setState(_clear));
  }

  void _clear() {
    _before?.dispose();
    _before = null;
  }

  @override
  void dispose() {
    _c.dispose();
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _Still(key: _shown, child: widget.child),
      if (_before case final before?)
        IgnorePointer(
          child: RawImage(image: before, fit: BoxFit.fill, opacity: _left),
        ),
    ],
  );
}

/// Paints its child on a layer of its own, which can be asked for a picture of
/// what it shows.
class _Still extends SingleChildRenderObjectWidget {
  const _Still({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStill();
}

class _RenderStill extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  /// What was on screen in the last frame. `RenderRepaintBoundary` gives none
  /// once something has changed.
  ui.Image? still(double pixelRatio) =>
      (layer as OffsetLayer?)?.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
}
