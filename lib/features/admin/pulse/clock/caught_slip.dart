import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import '../parts.dart';
import 'works.dart';

/// A slip caught between the teeth of two wheels. It shakes with the works.
/// Pull it out or tap it, and its page opens from it. If nothing is decided
/// there, the slip goes back between the teeth.
class CaughtSlip extends StatefulWidget {
  const CaughtSlip(
    this.decision, {
    super.key,
    required this.works,
    required this.lean,
    required this.onPull,
    required this.onFree,
  });
  final Decision decision;
  final Works works;

  /// How it stands in the teeth, in radians.
  final double lean;

  /// Called with the context of the slip, so that the page can grow out of it.
  /// The future completes when the page closes.
  final Future<void> Function(BuildContext sheet) onPull;

  /// Called with true when the slip comes loose, and with false when the teeth
  /// have it back.
  final ValueChanged<bool> onFree;

  static const size = Size(48, 60);

  @override
  State<CaughtSlip> createState() => _CaughtSlipState();
}

class _CaughtSlipState extends State<CaughtSlip> with TickerProviderStateMixin {
  /// How far the slip is from its place while it goes back into the teeth.
  late final _x = AnimationController.unbounded(vsync: this),
      _y = AnimationController.unbounded(vsync: this);

  /// The teeth hold on to the slip at first, so it lags behind the finger. Once
  /// it is loose, this runs from 0 to 1 and the slip catches up.
  late final _loose = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
  late final _moves = Listenable.merge([_x, _y, _loose, _finger]);
  final _finger = ValueNotifier(Offset.zero);
  final _sheet = GlobalKey();
  bool _out = false, _away = false;
  Duration _since = Duration.zero;

  /// How far the finger pulls before the teeth let go.
  static const _hold = 34.0;

  static Duration get _now => SchedulerBinding.instance.currentSystemFrameTimeStamp;

  Offset get _at =>
      Offset(_x.value, _y.value) +
      _finger.value * (.45 + .55 * Curves.easeOut.transform(_loose.value));

  @override
  void dispose() {
    for (final c in [_x, _y, _loose]) {
      c.dispose();
    }
    _finger.dispose();
    super.dispose();
  }

  void _grab(Offset _) {
    if (_away) return;
    _x.stop();
    _y.stop();
    _since = _now;
    Buzz.tick(context);
  }

  void _pull(DragUpdateDetails d) {
    if (_away) return;
    _finger.value += d.delta;
    if (_out || _finger.value.distance <= _hold) return;
    _out = true;
    Buzz.thud(context);
    context.calm ? _loose.value = 1 : _loose.forward();
    widget.onFree(true);
  }

  void _letGo(Offset speed) {
    if (_away) return;
    final pulled = _finger.value, tapped = pulled.distance < 5;
    // A quick drag up or down comes from somebody who wanted to scroll and
    // happened to start on the slip.
    final flick =
        _out &&
        _now - _since < const Duration(milliseconds: 140) &&
        pulled.dy.abs() > pulled.dx.abs() * 1.6;
    if (flick) _scroll(pulled.dy + speed.dy * .25);
    final at = _at;
    final opens = (_out && !flick) || tapped;
    _x.value = at.dx;
    _y.value = at.dy;
    _finger.value = Offset.zero;
    _loose.value = 0;
    if (tapped) Buzz.tap(context);
    opens ? _open() : _back(speed);
  }

  /// Opens the page. The slip stays where it was pulled to until that closes.
  Future<void> _open() async {
    _away = true;
    await widget.onPull(_sheet.currentContext ?? context);
    if (mounted && !context.calm) await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    _away = false;
    _back(Offset.zero);
  }

  void _back(Offset speed) {
    final loose = _out;
    _out = false;
    if (context.calm) {
      _x.value = _y.value = 0;
    } else {
      // A long way back has to end between the teeth, not beyond them.
      final spring = SpringDescription(
        mass: 1,
        stiffness: loose ? 260 : 420,
        damping: loose ? 21 : 13,
      );
      _x.animateWith(SpringSimulation(spring, _x.value, 0, speed.dx));
      _y.animateWith(SpringSimulation(spring, _y.value, 0, speed.dy));
    }
    if (loose) widget.onFree(false);
  }

  void _scroll(double by) {
    final page = Scrollable.maybeOf(context)?.position;
    if (page == null) return;
    final to = (page.pixels - by).clamp(page.minScrollExtent, page.maxScrollExtent);
    context.calm
        ? page.jumpTo(to)
        : page.animateTo(to, duration: Moves.settle, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final paper = widget.decision.paper.of(context);
    return Semantics(
      button: true,
      label: '${widget.decision.name}, ${widget.decision.what}. Caught in the works.',
      hint: 'Pull it out to decide',
      onTap: () => _away ? null : _open(),
      excludeSemantics: true,
      child: EagerDrag(
        onStart: _grab,
        onMove: _pull,
        onEnd: _letGo,
        child: Sway(
          also: _moves,
          pivot: const Alignment(0, .7),
          slide: (_) => _at,
          turn: (t) =>
              widget.lean * (1 - math.min(1, _at.distance / 90)) +
              (_out ? 0 : widget.works.travel(t) - widget.works.travel(t.floorToDouble() + .9)) *
                  .16,
          scale: (_) => 1 + math.min(.12, _at.distance / 500),
          child: CustomPaint(
            key: _sheet,
            size: CaughtSlip.size,
            painter: _SheetPainter(paper),
            child: Align(
              alignment: const Alignment(0, -.62),
              child: FaceAvatar(widget.decision.face, size: 26),
            ),
          ),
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
      ..drawPath(
        Path()..addPolygon([
          Offset(0, h * .72),
          Offset(w * .15, h * .8),
          Offset(w * .34, h * .9),
          Offset(w * .42, h * .76),
        ], true),
        fold,
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(w, h * .72),
          Offset(w * .86, h * .8),
          Offset(w * .68, h * .9),
          Offset(w * .6, h * .78),
        ], true),
        fold,
      )
      ..drawLine(Offset(w * .2, h * .6), Offset(w * .8, h * .6), ink)
      ..drawLine(Offset(w * .2, h * .69), Offset(w * .6, h * .69), ink);
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.paper != paper;
}
