import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import '../parts.dart';
import 'works.dart';

/// A slip that got between two teeth. It shakes with the works. Pull it out
/// and its page opens from it.
class CaughtSlip extends StatefulWidget {
  const CaughtSlip(this.decision, {super.key, required this.works, required this.lean, required this.onPull});
  final Decision decision;
  final Works works;

  /// How it stands in the teeth, in radians.
  final double lean;

  /// Called with the context of the sheet, so the page can grow out of it.
  final void Function(BuildContext sheet) onPull;

  static const size = Size(48, 60);

  @override
  State<CaughtSlip> createState() => _CaughtSlipState();
}

class _CaughtSlipState extends State<CaughtSlip> with TickerProviderStateMixin {
  late final _x = AnimationController.unbounded(vsync: this), _y = AnimationController.unbounded(vsync: this);
  Offset _finger = Offset.zero;
  bool _out = false;
  Duration _since = Duration.zero;

  static const _loose = 34.0;

  static Duration get _now => SchedulerBinding.instance.currentSystemFrameTimeStamp;

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  void _grab(Offset _) {
    _x.stop();
    _y.stop();
    _finger = Offset(_x.value, _y.value);
    _since = _now;
    Buzz.tick(context);
  }

  void _pull(DragUpdateDetails d) {
    _finger += d.delta;
    final far = _finger.distance;
    // The teeth hold on to it at first.
    if (!_out && far > _loose) {
      _out = true;
      Buzz.thud(context);
    }
    final at = _out ? _finger : _finger * .45;
    _x.value = at.dx;
    _y.value = at.dy;
  }

  void _letGo(Offset speed) {
    final tapped = _finger.distance < 5;
    // Someone who only wanted to scroll and happened to start here.
    final flick = _out && _now - _since < const Duration(milliseconds: 140) && _finger.dy.abs() > _finger.dx.abs() * 1.6;
    if (flick) _scroll(_finger.dy + speed.dy * .25);
    if ((_out && !flick) || tapped) {
      if (tapped) Buzz.tap(context);
      widget.onPull(context);
      // It is back in the teeth when the page closes, unless it was decided.
      _x.value = _y.value = 0;
    } else {
      const spring = SpringDescription(mass: 1, stiffness: 420, damping: 13);
      if (context.calm) {
        _x.value = _y.value = 0;
      } else {
        _x.animateWith(SpringSimulation(spring, _x.value, 0, speed.dx));
        _y.animateWith(SpringSimulation(spring, _y.value, 0, speed.dy));
      }
    }
    _finger = Offset.zero;
    _out = false;
  }

  void _scroll(double by) {
    final page = Scrollable.maybeOf(context)?.position;
    if (page == null) return;
    final to = (page.pixels - by).clamp(page.minScrollExtent, page.maxScrollExtent);
    context.calm ? page.jumpTo(to) : page.animateTo(to, duration: Moves.settle, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final paper = widget.decision.paper.of(context);
    return Semantics(
      button: true,
      label: '${widget.decision.who.styled}, ${widget.decision.what}. Caught in the works.',
      hint: 'Pull it out to decide',
      onTap: () => widget.onPull(context),
      excludeSemantics: true,
      child: EagerDrag(
        onStart: _grab,
        onMove: _pull,
        onEnd: _letGo,
        child: AnimatedBuilder(
          animation: Listenable.merge([_x, _y, time]),
          child: RepaintBoundary(child: CustomPaint(size: CaughtSlip.size, painter: _SheetPainter(paper), child: Align(alignment: const Alignment(0, -.62), child: FaceAvatar.of(widget.decision.who, size: 26)))),
          builder: (context, sheet) {
            final far = Offset(_x.value, _y.value).distance;
            final shake = widget.works.travel(time.value) - widget.works.travel(time.value.floorToDouble() + .9);
            return Transform.translate(
              offset: Offset(_x.value, _y.value),
              child: Transform.rotate(angle: widget.lean * (1 - math.min(1, far / 90)) + shake * .16, alignment: const Alignment(0, .7), child: Transform.scale(scale: 1 + math.min(.12, far / 500), child: sheet)),
            );
          },
        ),
      ),
    );
  }
}

/// The slip itself: a line or two of writing, and a foot that the teeth have
/// creased.
class _SheetPainter extends CustomPainter {
  _SheetPainter(this.paper);
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sheet = Path()
      ..moveTo(2, 0)
      ..lineTo(w - 2, 0)
      ..lineTo(w, h * .72)
      ..lineTo(w * .86, h * .8)
      ..lineTo(w * .9, h * .93)
      ..lineTo(w * .68, h * .9)
      ..lineTo(w * .5, h)
      ..lineTo(w * .34, h * .9)
      ..lineTo(w * .12, h * .95)
      ..lineTo(w * .15, h * .8)
      ..lineTo(0, h * .72)
      ..close();
    final fold = Paint()..color = Color.lerp(paper, const Color(0xFF2A1A3E), .16)!;
    final ink = Paint()
      ..color = Hues.slipInk.withValues(alpha: .42)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(sheet.shift(const Offset(2, 4)), Paint()..color = const Color(0x55150A1E))
      ..drawPath(sheet, Paint()..color = paper)
      ..drawPath(Path()..addPolygon([Offset(0, h * .72), Offset(w * .15, h * .8), Offset(w * .34, h * .9), Offset(w * .42, h * .76)], true), fold)
      ..drawPath(Path()..addPolygon([Offset(w, h * .72), Offset(w * .86, h * .8), Offset(w * .68, h * .9), Offset(w * .6, h * .78)], true), fold)
      ..drawLine(Offset(w * .2, h * .6), Offset(w * .8, h * .6), ink)
      ..drawLine(Offset(w * .2, h * .69), Offset(w * .6, h * .69), ink);
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.paper != paper;
}
