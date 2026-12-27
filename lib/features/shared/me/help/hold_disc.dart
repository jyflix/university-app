import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../../../../core/core.dart';

/// The red of an emergency, the same by day and by night.
const alarmRed = Color(0xFFC4231A);
const alarmDeep = Color(0xFF8C140E);

/// The very large button that calls for help. It has to be held: a ring of
/// marks fills around it, and the phone buzzes faster and faster until the
/// call goes out.
class HoldDisc extends StatefulWidget {
  const HoldDisc({
    super.key,
    required this.hold,
    required this.size,
    required this.onLetGo,
    required this.onDone,
  });

  /// Runs from 0 to 1 while the button is held, and back when it is let go. The
  /// page shares it, to turn red at the same pace.
  final AnimationController hold;
  final double size;
  final VoidCallback onLetGo;
  final VoidCallback onDone;

  @override
  State<HoldDisc> createState() => _HoldDiscState();
}

class _HoldDiscState extends State<HoldDisc> {
  static const _buzzes = 20;
  int _buzzed = 0;
  bool _down = false;

  @override
  void initState() {
    super.initState();
    widget.hold.addListener(_beat);
  }

  @override
  void dispose() {
    widget.hold.removeListener(_beat);
    super.dispose();
  }

  /// The value of the hold at which buzz [k] is due. The gaps get shorter
  /// towards the end.
  static double _due(int k) => 1 - math.pow(1 - k / _buzzes, 1.9).toDouble();

  void _beat() {
    if (!_down) return;
    while (_buzzed < _buzzes && widget.hold.value >= _due(_buzzed + 1)) {
      _buzzed++;
      _buzzed < _buzzes * .6 ? Buzz.tap(context) : Buzz.thud(context);
    }
    if (widget.hold.value >= 1) {
      _down = false;
      widget.onDone();
    }
  }

  void _start() {
    _buzzed = 0;
    _down = true;
    Buzz.thud(context);
    widget.hold.forward(from: 0);
  }

  void _stop() {
    if (!_down || !mounted) return;
    _down = false;
    widget.hold.animateBack(
      0,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
    widget.onLetGo();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Call for help',
    hint: 'Tells the gate and the warden at once',
    onTap: widget.onDone,
    child: ExcludeSemantics(
      child: Listener(
        onPointerDown: (_) => _start(),
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        // A shaking finger must not scroll the page away from the button.
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
          },
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: widget.hold,
              builder: (context, _) {
                final t = widget.hold.value;
                return CustomPaint(
                  painter: _DiscPainter(t, context.calm ? null : Ambient.of(context)),
                  child: SizedBox.square(
                    dimension: widget.size,
                    child: Center(
                      child: t > 0
                          ? Text(
                              '${math.max(1, (3 * (1 - t)).ceil())}',
                              textScaler: TextScaler.noScaling,
                              style: T.figureLarge.size(widget.size * .42).tint(Colors.white),
                            )
                          : MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.15,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Hold',
                                    style: T
                                        .style(widget.size * .19, 780, width: 114, height: 1)
                                        .tint(Colors.white),
                                  ),
                                  const SizedBox(height: 4),
                                  Text('for three seconds', style: T.label.tint(Colors.white)),
                                ],
                              ),
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _DiscPainter extends CustomPainter {
  _DiscPainter(this.t, this.time) : super(repaint: time);
  final double t;
  final ValueNotifier<double>? time;
  static const _marks = 45;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final beat = (time?.value ?? 0) * .4;
    if (t == 0) {
      // Slow rings, so that the button is found without reading.
      for (var i = 0; i < 2; i++) {
        final f = (beat + i / 2) % 1;
        canvas.drawCircle(
          c,
          r * (.8 + .3 * f),
          Paint()..color = alarmRed.withValues(alpha: .2 * (1 - f)),
        );
      }
    }
    final press = Curves.easeOut.transform(math.min(1, t * 9));
    canvas.drawCircle(
      c,
      r * (.82 - .05 * press),
      Paint()..color = Color.lerp(alarmRed, alarmDeep, press)!,
    );
    final mark = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .042;
    for (var i = 0; i < _marks; i++) {
      final on = t > 0 && i / _marks < t;
      final near = (1 - ((t * _marks - i).abs() / 5)).clamp(0.0, 1.0) * press;
      final a = i / _marks * 2 * math.pi - math.pi / 2;
      final d = Offset(math.cos(a), math.sin(a));
      mark.color = Colors.white.withValues(alpha: press * (on ? 1 : .3));
      canvas.drawLine(c + d * r * .87, c + d * r * (.93 + .09 * near), mark);
    }
  }

  @override
  bool shouldRepaint(_DiscPainter old) => old.t != t || old.time != time;
}

/// The page behind the button going red while it is held.
class FloodPainter extends CustomPainter {
  FloodPainter(this.hold, this.from) : super(repaint: hold);
  final Animation<double> hold;

  /// Returns the middle of the button, or null before it is laid out.
  final Offset? Function() from;

  @override
  void paint(Canvas canvas, Size size) {
    final t = hold.value;
    final c = from();
    if (t <= 0 || c == null) return;
    final far = math.max(c.dy, size.height - c.dy) + size.width / 2;
    canvas.drawCircle(
      c,
      90 + (far - 90) * Curves.easeInOut.transform(math.min(1, t * 3.4)),
      Paint()..color = alarmRed,
    );
  }

  @override
  bool shouldRepaint(FloodPainter old) => false;
}
