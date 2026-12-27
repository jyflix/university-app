import 'package:flutter/physics.dart';

import '../../../../core/core.dart';

/// A sealed certificate. It unfolds when it is first shown, and a sideways drag
/// tilts it, so that the light moves over its gold seal.
class HeldPaper extends StatefulWidget {
  const HeldPaper(this.request, {super.key, this.onOpen});
  final PaperRequest request;

  /// Called once it has unfolded.
  final VoidCallback? onOpen;

  @override
  State<HeldPaper> createState() => _HeldPaperState();
}

class _HeldPaperState extends State<HeldPaper> with TickerProviderStateMixin {
  /// How far it is tilted to the side and up or down. A finger takes it from -1
  /// to 1, the spring a little further.
  final _tilt = ValueNotifier(Offset.zero);
  late final _x = AnimationController.unbounded(vsync: this)..addListener(_move);
  late final _y = AnimationController.unbounded(vsync: this)..addListener(_move);

  /// Where the finger came down, on the whole screen.
  Offset _from = Offset.zero;

  static const _spring = SpringDescription(mass: 1, stiffness: 150, damping: 11);

  void _move() => _tilt.value = Offset(_x.value, _y.value);

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    _tilt.dispose();
    super.dispose();
  }

  void _hold(DragStartDetails d) {
    _from = d.globalPosition;
    Buzz.tick(context);
  }

  void _drag(DragUpdateDetails d) {
    final by = (d.globalPosition - _from) / 150;
    _x.value = by.dx.clamp(-1.0, 1.0);
    _y.value = by.dy.clamp(-1.0, 1.0);
  }

  void _drop([DragEndDetails? d]) {
    if (context.calm) {
      _x.value = _y.value = 0;
      return;
    }
    _x.animateWith(
      SpringSimulation(
        _spring,
        _x.value,
        0,
        ((d?.velocity.pixelsPerSecond.dx ?? 0) / 150).clamp(-6, 6),
      ),
    );
    _y.animateWith(SpringSimulation(_spring, _y.value, 0, 0));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: _hold,
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _drop,
    onHorizontalDragCancel: _drop,
    child: ValueListenableBuilder(
      valueListenable: _tilt,
      child: Unfold(
        onDone: widget.onOpen,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.12,
          child: PaperSlip(widget.request, lift: 1.4, tilt: _tilt),
        ),
      ),
      builder: (context, k, paper) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .0012)
          ..rotateY(k.dx * .42)
          ..rotateX(-k.dy * .32),
        child: paper,
      ),
    ),
  );
}
