import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';

/// Litres that fit into the tank of a bus.
const tankLitres = 160.0;

/// The tank as a dial with a heavy needle, and the pump. The pump runs for as
/// long as it is held.
class FuelGauge extends StatefulWidget {
  const FuelGauge({super.key, required this.litres, required this.onFill});
  final double litres;

  /// Called with the litres that went in, once the pump stops.
  final ValueChanged<double> onFill;

  @override
  State<FuelGauge> createState() => _FuelGaugeState();
}

class _FuelGaugeState extends State<FuelGauge> with TickerProviderStateMixin {
  late final _needle = AnimationController.unbounded(vsync: this, value: 0);
  late final Ticker _pump = createTicker(_flow);
  Duration _last = Duration.zero;
  double _in = 0;
  static const _perSecond = 14.0;

  double get _now => math.min(tankLitres, widget.litres + _in);
  bool get _full => widget.litres >= tankLitres;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _swing(_now / tankLitres);
  }

  @override
  void didUpdateWidget(FuelGauge old) {
    super.didUpdateWidget(old);
    if (old.litres != widget.litres) _swing(_now / tankLitres);
  }

  void _swing(double to) {
    if (context.calm) {
      _needle.value = to;
    } else {
      _needle.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 38, damping: 5.2),
          _needle.value,
          to,
          _needle.velocity,
        ),
      );
    }
  }

  void _flow(Duration at) {
    final dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    final before = _in ~/ 5;
    setState(() => _in = math.min(tankLitres - widget.litres, _in + _perSecond * dt));
    if (_in ~/ 5 != before) Buzz.tick(context);
    _needle.value = _now / tankLitres + math.sin(at.inMilliseconds / 90) * .004;
    if (_now >= tankLitres) _stop();
  }

  void _start([_]) {
    if (_full || _pump.isActive) return;
    Buzz.tap(context);
    _last = Duration.zero;
    _pump.start();
  }

  void _stop([_]) {
    if (!_pump.isActive) return;
    _pump.stop();
    Buzz.thud(context);
    final litres = _in;
    _in = 0;
    if (litres > 0) widget.onFill(litres);
    setState(() {});
  }

  @override
  void dispose() {
    _needle.dispose();
    _pump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final litres = _now.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Fuel, $litres of ${tankLitres.round()} litres',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 204,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(child: CustomPaint(painter: _GaugePainter(_needle, h))),
                  ),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RollingNumber(
                          litres,
                          style: T.figureLarge.size(40),
                          duration: _pump.isActive
                              ? const Duration(milliseconds: 120)
                              : const Duration(milliseconds: 700),
                        ),
                        Text('of ${tankLitres.round()} litres', style: T.small.tint(h.inkSoft)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          button: true,
          enabled: !_full,
          label: 'Fill the tank',
          onTap: _full ? null : () => widget.onFill(tankLitres - widget.litres),
          child: ExcludeSemantics(
            child: Listener(
              onPointerDown: _start,
              onPointerUp: _stop,
              onPointerCancel: _stop,
              // Claims the long press, so that holding the pump does not scroll
              // the page.
              child: GestureDetector(
                onLongPress: () {},
                child: AnimatedContainer(
                  duration: context.motion(Moves.quick),
                  constraints: const BoxConstraints(minHeight: 64),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: ShapeDecoration(
                    color: _full ? h.well : (_pump.isActive ? h.bloom : h.bloomWash),
                    shape: Corners.soft(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_gas_station_rounded,
                        size: 26,
                        color: _full ? h.inkFaint : (_pump.isActive ? h.onBloom : h.bloomText),
                      ),
                      const SizedBox(width: 11),
                      Flexible(
                        child: Text(
                          _full
                              ? 'The tank is full'
                              : (_pump.isActive ? 'Filling, let go to stop' : 'Hold to fill up'),
                          textAlign: TextAlign.center,
                          style: T.lead
                              .size(18)
                              .tint(
                                _full ? h.inkFaint : (_pump.isActive ? h.onBloom : h.bloomText),
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value, this.hues) : super(repaint: value);
  final Animation<double> value;
  final Hues hues;

  static final _words = {
    for (final w in ['E', 'F'])
      w: TextPainter(
        text: TextSpan(
          text: w,
          style: T.heading.size(20).weight(760).tint(const Color(0xFFFFF4E2)),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width / 2, size.height * .6);
    final c = Offset(size.width / 2, r + 2);
    const from = math.pi * 1.06, all = math.pi * .88;
    final p = Paint();
    final face = Path()
      ..addArc(Rect.fromCircle(center: c, radius: r), math.pi - .13, math.pi + .26)
      ..close();
    canvas.drawPath(face, p..color = const Color(0xFF2B2338));
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas
      ..drawArc(
        Rect.fromCircle(center: c, radius: r - 13),
        from,
        all,
        false,
        arc..color = const Color(0xFF5C5270),
      )
      ..drawArc(
        Rect.fromCircle(center: c, radius: r - 13),
        from,
        all * .15,
        false,
        arc..color = const Color(0xFFFF6A4D),
      );
    final mark = Paint()
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFF4E2);
    for (var i = 0; i <= 8; i++) {
      final a = from + all * i / 8, long = i % 4 == 0;
      canvas.drawLine(
        c + Offset.fromDirection(a, r - 21),
        c + Offset.fromDirection(a, r - (long ? 38 : 30)),
        mark..strokeWidth = long ? 4 : 2.2,
      );
    }
    for (final (word, a) in [('E', from + .2), ('F', from + all - .2)]) {
      final t = _words[word]!;
      t.paint(canvas, c + Offset.fromDirection(a, r - 56) - Offset(t.width / 2, t.height / 2));
    }
    final a = from + all * value.value.clamp(-.03, 1.03);
    canvas
      ..drawLine(
        c - Offset.fromDirection(a, 14),
        c + Offset.fromDirection(a, r - 24),
        mark
          ..strokeWidth = 5.5
          ..color = const Color(0xFFFF6A4D),
      )
      ..drawCircle(c, 13, p..color = const Color(0xFF6D6480))
      ..drawCircle(c, 6, p..color = const Color(0xFFFFF4E2));
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.hues != hues;
}
