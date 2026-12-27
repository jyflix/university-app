import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import '../plan/plan_ink.dart';

/// A hex bolt with a ratchet spanner on it. Turn the spanner clockwise around
/// the bolt; back the other way it only clicks. It gets harder towards the
/// end, then it seats with a thud.
class Bolt extends StatefulWidget {
  const Bolt({super.key, required this.onTight, required this.tight});

  /// Called once, when the bolt has seated.
  final VoidCallback onTight;

  /// Whether the job is done already. The bolt is then in, without a spanner.
  final bool tight;

  @override
  State<Bolt> createState() => BoltState();
}

/// Public, so that a button can [tighten] the bolt as well.
class BoltState extends State<Bolt> with TickerProviderStateMixin {
  /// How far it is in, 0 to 1, and the angle of the spanner.
  final _turned = ValueNotifier<({double depth, double arm})>((depth: 0, arm: _rest));
  late final AnimationController _back = AnimationController.unbounded(vsync: this)
    ..addListener(() => _turned.value = (depth: _turned.value.depth, arm: _back.value));
  late final AnimationController _alone = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _thud = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  double? _finger;
  bool _done = false;
  int _click = 0;

  static const _rest = math.pi * .72;

  /// Turns of the bolt until it is tight.
  static const _turns = 1.75;

  @override
  void initState() {
    super.initState();
    _done = widget.tight;
    if (_done) _turned.value = (depth: 1, arm: _rest);
  }

  @override
  void didUpdateWidget(Bolt oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The job was sent back, so the bolt is loose again.
    if (oldWidget.tight && !widget.tight) {
      _done = false;
      _turned.value = (depth: 0, arm: _rest);
    }
  }

  @override
  void dispose() {
    _turned.dispose();
    _back.dispose();
    _alone.dispose();
    _thud.dispose();
    super.dispose();
  }

  /// Turns the bolt all the way in without a finger on the spanner.
  void tighten() => _runIn(const Duration(milliseconds: 1500), Curves.easeInOutSine);

  /// Turns the bolt the rest of the way in [time], then seats it.
  void _runIn(Duration time, Curve curve) {
    if (_done || _alone.isAnimating) return;
    _finger = null;
    _back.stop();
    if (context.calm) return _seat();
    final from = _turned.value;
    _alone.duration = time;
    final ease = CurvedAnimation(parent: _alone, curve: curve);
    void step() {
      final depth = from.depth + (1 - from.depth) * ease.value;
      _set(depth, from.arm + (depth - from.depth) * _turns * math.pi * 2);
    }

    ease.addListener(step);
    _alone.forward(from: 0).whenComplete(() {
      ease.dispose();
      if (mounted) _seat();
    });
  }

  void _set(double depth, double arm) {
    _turned.value = (depth: depth, arm: arm);
    final click = (arm / (math.pi / 12)).floor();
    if (click != _click) {
      _click = click;
      Buzz.tick(context);
    }
  }

  void _grab(Offset at, Offset middle) {
    if (_done || _alone.isAnimating) return;
    _back.stop();
    _finger = (at - middle).direction;
  }

  void _drag(Offset at, Offset middle) {
    final was = _finger;
    if (was == null || _done || _alone.isAnimating) return;
    final now = (at - middle).direction;
    var by = now - was;
    if (by > math.pi) by -= math.pi * 2;
    if (by < -math.pi) by += math.pi * 2;
    _finger = now;
    final t = _turned.value;
    if (by <= 0) return _set(t.depth, t.arm + by);
    // The bolt follows the finger less and less. The last bit it turns by
    // itself.
    final gives = 1 - .5 * Curves.easeIn.transform(t.depth);
    final depth = math.min(1.0, t.depth + by * gives / (_turns * math.pi * 2));
    _set(depth, t.arm + by * gives);
    if (depth > .94) _runIn(const Duration(milliseconds: 170), Curves.easeInQuad);
  }

  void _drop() {
    _finger = null;
    if (_done || _alone.isAnimating || context.calm) return;
    // The spanner hangs down by its own weight.
    final arm = _turned.value.arm, turn = math.pi * 2;
    final rest = _rest + ((arm - _rest) / turn).round() * turn;
    _back.value = arm;
    _back.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 46, damping: 9), arm, rest, 0),
    );
  }

  void _seat() {
    _done = true;
    _finger = null;
    _turned.value = (depth: 1, arm: _turned.value.arm);
    Buzz.thud(context);
    if (!context.calm) _thud.forward(from: 0);
    widget.onTight();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final middle = box.biggest.center(Offset.zero);
      return Semantics(
        container: true,
        button: true,
        label: widget.tight ? 'The bolt is tight' : 'Tighten the bolt',
        onTap: widget.tight ? null : tighten,
        child: EagerDrag(
          catches: (at) => !_done && (at - middle).distance < box.biggest.shortestSide * .5,
          onStart: (at) => _grab(at, middle),
          onMove: (d) => _drag(d.localPosition, middle),
          onEnd: (_) => _drop(),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _BoltPainter(
                _turned,
                _thud,
                PlanInk.of(context),
                IndoorLight.of(context),
                widget.tight,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _BoltPainter extends CustomPainter {
  _BoltPainter(this.turned, this.thud, this.ink, this.light, this.tight)
    : super(repaint: Listenable.merge([turned, thud]));
  final ValueNotifier<({double depth, double arm})> turned;
  final Animation<double> thud;
  final PlanInk ink;
  final IndoorLight light;

  /// Whether the job is done. The spanner is then put away.
  final bool tight;

  static Path _hex(double r) =>
      Path()
        ..addPolygon([for (var i = 0; i < 6; i++) Offset.fromDirection(i * math.pi / 3, r)], true);

  @override
  void paint(Canvas canvas, Size size) {
    final (:depth, :arm) = turned.value;
    final u = size.shortestSide / 200;
    final shake = math.sin(thud.value * math.pi * 7) * (1 - thud.value) * 4;
    final p = Paint();
    canvas
      ..save()
      ..translate(size.width / 2 + shake, size.height / 2)
      ..scale(u);
    // How tight it is, as an arc on the drawing.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const ring = Rect.fromLTRB(-64, -64, 64, 64);
    for (var i = 0; i <= 24; i++) {
      final a = -math.pi / 2 + i / 24 * math.pi * 2;
      canvas.drawLine(
        Offset.fromDirection(a, 70),
        Offset.fromDirection(a, i % 6 == 0 ? 78 : 74),
        arc
          ..strokeWidth = 1.4
          ..color = ink.soft.withValues(alpha: .8),
      );
    }
    canvas
      ..drawArc(
        ring,
        0,
        math.pi * 2,
        false,
        arc
          ..strokeWidth = 5
          ..color = ink.shade,
      )
      ..drawArc(
        ring,
        -math.pi / 2,
        math.pi * 2 * depth,
        false,
        arc
          ..strokeWidth = 5
          ..color = tight ? const Color(0xFF8CE0A6) : ink.mark,
      );
    // The plate it goes into, the washer, and the bolt sinking onto it.
    final gap = (1 - depth) * 9;
    canvas
      ..drawCircle(Offset.zero, 52, p..color = light.on(const Color(0xFFAEB8C2)))
      ..drawCircle(const Offset(0, 0), 46, p..color = light.on(const Color(0xFFC6CFD8)))
      ..drawCircle(
        Offset(gap * .7, gap),
        36,
        p..color = const Color(0xFF1B1440).withValues(alpha: .26),
      )
      ..drawCircle(Offset(-gap * .2, -gap * .4), 35, p..color = light.on(const Color(0xFFE7ECF0)))
      ..drawCircle(Offset(-gap * .2, -gap * .4), 29, p..color = light.on(const Color(0xFFB4BEC9)))
      ..save()
      ..translate(-gap * .5, -gap)
      ..rotate(depth * BoltState._turns * math.pi * 2)
      ..drawPath(_hex(27), p..color = light.on(const Color(0xFF7C8794)))
      ..drawPath(_hex(23.5), p..color = light.on(const Color(0xFF98A4B1)))
      ..drawCircle(Offset.zero, 17, p..color = light.on(const Color(0xFFA9B5C1)))
      ..drawLine(
        const Offset(-7, 0),
        const Offset(7, 0),
        arc
          ..strokeWidth = 3
          ..color = light.on(const Color(0xFF7C8794)),
      )
      ..restore();
    if (!tight) {
      canvas
        ..translate(-gap * .5, -gap)
        ..rotate(arm);
      _spanner(canvas, p);
    }
    canvas.restore();
  }

  void _spanner(Canvas canvas, Paint p) {
    final body = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 41))
      ..addPath(_hex(28), Offset.zero);
    final handle = RRect.fromLTRBR(30, -10, 97, 10, const Radius.circular(10));
    canvas
      ..drawRRect(
        handle.shift(const Offset(3, 5)),
        p..color = const Color(0xFF1B1440).withValues(alpha: .28),
      )
      ..drawRRect(handle, p..color = light.on(const Color(0xFFE05A2B)))
      ..drawRRect(
        RRect.fromLTRBR(32, -9, 96, -4, const Radius.circular(4)),
        p..color = light.on(const Color(0xFFF58A5C)),
      )
      ..drawCircle(const Offset(88, 0), 4.4, p..color = ink.shade)
      ..drawRect(const Rect.fromLTRB(28, -12, 48, 12), p..color = light.on(const Color(0xFFD5DCE3)))
      ..drawPath(body, p..color = light.on(const Color(0xFFE4E9EE)))
      ..drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 38.4),
        math.pi * .9,
        math.pi * .8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: .8),
      );
  }

  @override
  bool shouldRepaint(_BoltPainter old) =>
      old.tight != tight || old.ink != ink || old.light != light;
}
