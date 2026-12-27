import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';

/// The dashboard with the ignition key, which turns under the finger against a
/// spring. At "on" the lamps glow and the needles rise. Held at "start", the
/// starter runs until the engine catches. The key is locked until [ready].
class Dash extends StatefulWidget {
  const Dash({
    super.key,
    required this.ready,
    required this.fuel,
    required this.onStart,
    required this.onLocked,
  });
  final bool ready;

  /// How full the tank is, 0 to 1.
  final double fuel;
  final VoidCallback onStart;

  /// Called when somebody tries to turn the locked key.
  final VoidCallback onLocked;

  @override
  State<Dash> createState() => DashState();
}

/// Angles of the key in radians: off, on and start, and how far it moves while
/// it is locked.
const _off = -1.05, _on = 0.0, _go = 1.05, _lock = -.8;

/// Public, so that a button on the page can [turn] the key as well.
class DashState extends State<Dash> with TickerProviderStateMixin {
  late final _key = AnimationController.unbounded(vsync: this, value: _off)..addListener(_notch);
  late final _power = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// Runs while the key is held at start. When it is through, the engine is on.
  late final _crank = AnimationController(vsync: this, duration: const Duration(milliseconds: 820))
    ..addStatusListener(_caught);
  double _pull = 0;
  double _last = 0;
  bool _held = false;
  bool _wasOn = false;
  bool _told = false;
  bool _started = false;
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 26);

  @override
  void dispose() {
    _key.dispose();
    _power.dispose();
    _crank.dispose();
    super.dispose();
  }

  void _notch() {
    final on = _key.value > _on - .2;
    if (on != _wasOn) {
      _wasOn = on;
      Buzz.tick(context);
      context.calm
          ? _power.value = on ? 1 : 0
          : (on ? _power.forward() : _power.animateBack(0, duration: Moves.brisk));
    }
    final cranking = _key.value > _go - .2;
    if (cranking && !_crank.isAnimating && !_started) {
      Buzz.tap(context);
      _crank.forward(from: 0);
    } else if (!cranking && _crank.isAnimating) {
      _crank.reset();
    }
  }

  void _caught(AnimationStatus s) {
    if (s != AnimationStatus.completed || _started) return;
    _started = true;
    widget.onStart();
  }

  void _grab(Offset at, Offset center) {
    _held = true;
    _told = false;
    _key.stop();
    _pull = _key.value;
    _last = (at - center).direction;
  }

  void _turn(Offset at, Offset center) {
    if (!_held) return;
    if ((at - center).distance < 8) return;
    final a = (at - center).direction;
    var by = a - _last;
    if (by > math.pi) by -= 2 * math.pi;
    if (by < -math.pi) by += 2 * math.pi;
    _last = a;
    _pull = (_pull + by).clamp(_off - .4, _go + 1.6);
    if (!widget.ready) {
      // The steering lock: a little play, then nothing.
      _key.value = _off + math.min(_lock - _off, math.max(0, _pull - _off) * .5);
      if (!_told && _pull > _lock + .2) {
        _told = true;
        Buzz.thud(context);
        widget.onLocked();
      }
      return;
    }
    // Past "on" the starter spring pushes back.
    _key.value = _pull <= _on ? math.max(_off, _pull) : math.min(_go, _on + (_pull - _on) * .74);
  }

  void _drop([Offset _ = Offset.zero]) {
    if (!_held) return;
    _held = false;
    _spin(widget.ready && _key.value > (_off + _on) / 2 ? _on : _off);
  }

  void _spin(double to) => context.calm
      ? _key.value = to
      : _key.animateWith(SpringSimulation(_spring, _key.value, to, 0));

  /// Turns the key by itself and starts the engine, for those who cannot or do
  /// not want to drag it.
  Future<void> turn() async {
    if (_started) return;
    if (!widget.ready) {
      Buzz.thud(context);
      return widget.onLocked();
    }
    if (context.calm) {
      _started = true;
      return widget.onStart();
    }
    await _key
        .animateTo(_on, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic)
        .orCancel
        .catchError((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) {
      await _key
          .animateTo(_go, duration: const Duration(milliseconds: 260))
          .orCancel
          .catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.ready,
    label: 'Ignition key',
    hint: widget.ready ? 'Starts the engine' : 'Locked until the bus is checked',
    onTap: turn,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, 188);
        final center = Offset(size.width / 2, 108);
        return EagerDrag(
          catches: (at) => (at - center).distance < 84,
          onStart: (at) => _grab(at, center),
          onMove: (d) => _turn(d.localPosition, center),
          onEnd: _drop,
          child: RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _DashPainter(
                _key,
                _power,
                _crank,
                Ambient.of(context),
                center: center,
                ready: widget.ready,
                fuel: widget.fuel,
                dark: context.hues.dark,
                hint: widget.ready && !context.calm,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(
    this.key,
    this.power,
    this.crank,
    this.time, {
    required this.center,
    required this.ready,
    required this.fuel,
    required this.dark,
    required this.hint,
  }) : super(repaint: Listenable.merge([key, power, crank, time]));
  final Animation<double> key, power, crank;
  final ValueNotifier<double> time;
  final Offset center;
  final bool ready;
  final double fuel;
  final bool dark;
  final bool hint;

  static const _cream = Color(0xFFFFF4E2), _amber = Color(0xFFFFB627);
  static final _words = {
    for (final w in ['Off', 'On', 'Start', 'km/h', 'Fuel'])
      w: TextPainter(
        text: TextSpan(text: w, style: T.tiny.size(13).weight(640).tint(_cream)),
        textDirection: TextDirection.ltr,
      )..layout(),
  };

  void _say(Canvas canvas, String word, Offset at) {
    final p = _words[word]!;
    p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final shake = crank.isAnimating ? math.sin(crank.value * 95) * 1.6 : 0.0;
    canvas
      ..save()
      ..translate(shake * .5, shake);
    final panel = RSuperellipse.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(44),
      topRight: const Radius.circular(44),
      bottomLeft: const Radius.circular(24),
      bottomRight: const Radius.circular(24),
    );
    canvas
      ..drawRSuperellipse(
        panel,
        p..color = dark ? const Color(0xFF2A2338) : const Color(0xFF2B2338),
      )
      ..drawRSuperellipse(
        RSuperellipse.fromRectAndCorners(
          const Offset(0, 7) & Size(size.width, size.height - 7),
          topLeft: const Radius.circular(42),
          topRight: const Radius.circular(42),
          bottomLeft: const Radius.circular(24),
          bottomRight: const Radius.circular(24),
        ),
        p..color = dark ? const Color(0xFF362D47) : const Color(0xFF3A3149),
      );

    final r = math.min(42.0, size.width * .118);
    final sweep = math.sin(Curves.easeInOut.transform(power.value) * math.pi);
    final left = Offset(r + 14, center.dy - 6), right = Offset(size.width - r - 14, center.dy - 6);
    _dial(canvas, left, r, sweep * .96, 12, null);
    _say(canvas, 'km/h', left + Offset(0, r + 15));
    _dial(
      canvas,
      right,
      r,
      math.max(sweep * .96, Curves.easeOut.transform(power.value) * fuel),
      8,
      .16,
    );
    _say(canvas, 'Fuel', right + Offset(0, r + 15));
    _lamps(canvas, size);
    _barrel(canvas);
    canvas.restore();
  }

  void _dial(Canvas canvas, Offset c, double r, double value, int marks, double? low) {
    final p = Paint();
    canvas
      ..drawCircle(c, r, p..color = const Color(0xFF14101B))
      ..drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFF6D6480),
      );
    const from = math.pi * .78, all = math.pi * 1.44;
    final mark = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i <= marks; i++) {
      final t = i / marks, a = from + all * t, long = i % 2 == 0;
      canvas.drawLine(
        c + Offset.fromDirection(a, r * .84),
        c + Offset.fromDirection(a, r * (long ? .66 : .75)),
        mark
          ..strokeWidth = long ? 2.2 : 1.3
          ..color = low != null && t <= low
              ? const Color(0xFFFF6A4D)
              : _cream.withValues(alpha: .4 + .6 * power.value),
      );
    }
    canvas
      ..drawLine(
        c - Offset.fromDirection(from + all * value, r * .16),
        c + Offset.fromDirection(from + all * value, r * .7),
        mark
          ..strokeWidth = 3
          ..color = const Color(0xFFFF6A4D),
      )
      ..drawCircle(c, r * .12, p..color = _cream);
  }

  /// The glow coil and the battery light up when the key is on.
  void _lamps(Canvas canvas, Size size) {
    final glow = power.value;
    for (final (i, x) in [center.dx - 24, center.dx + 24].indexed) {
      final c = Offset(x, 25);
      final color = Color.lerp(
        const Color(0xFF6D6480),
        i == 0 ? _amber : const Color(0xFFFF6A4D),
        glow,
      )!;
      if (glow > 0) canvas.drawCircle(c, 15, Paint()..color = color.withValues(alpha: .18 * glow));
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      if (i == 0) {
        final p = Path()
          ..moveTo(c.dx - 10, c.dy + 3)
          ..lineTo(c.dx - 6, c.dy + 3);
        for (final dx in const [-5.0, -.5, 4.0]) {
          p.addArc(
            Rect.fromCircle(center: c + Offset(dx + .5, 0), radius: 3.6),
            math.pi * .75,
            math.pi * 1.5,
          );
        }
        canvas.drawPath(
          p
            ..moveTo(c.dx + 7, c.dy + 3)
            ..lineTo(c.dx + 10, c.dy + 3),
          line,
        );
      } else {
        canvas
          ..drawRRect(
            RRect.fromLTRBR(c.dx - 9, c.dy - 4, c.dx + 9, c.dy + 6, const Radius.circular(1.5)),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(c.dx - 5, c.dy - 7)
              ..lineTo(c.dx - 5, c.dy - 5)
              ..moveTo(c.dx + 5, c.dy - 7)
              ..lineTo(c.dx + 5, c.dy - 5)
              ..moveTo(c.dx - 5.5, c.dy + 1)
              ..lineTo(c.dx - 2.5, c.dy + 1)
              ..moveTo(c.dx + 2.5, c.dy + 1)
              ..lineTo(c.dx + 5.5, c.dy + 1)
              ..moveTo(c.dx + 4, c.dy - .5)
              ..lineTo(c.dx + 4, c.dy + 2.5),
            line,
          );
      }
    }
  }

  void _barrel(Canvas canvas) {
    final p = Paint();
    const r = 43.0;
    for (final (word, a) in const [('Off', _off), ('On', _on), ('Start', _go)]) {
      _say(
        canvas,
        word,
        center + Offset(math.sin(a), -math.cos(a)) * (r + (a == _on ? 13 : 17)) + Offset(a * 6, 0),
      );
    }
    canvas
      ..drawCircle(center, r, p..color = const Color(0xFF14101B))
      ..drawCircle(center, r - 4, p..color = const Color(0xFFA9B4C0))
      ..drawCircle(center, r - 8, p..color = const Color(0xFFD5DCE4));
    if (hint) {
      // An arc that shows which way to turn the key, until it is on.
      final wave = (time.value * .55) % 1,
          idle = (1 - (key.value - _off) / (_on - _off)).clamp(0.0, 1.0);
      final from = _off + (_go - _off) * wave * .8;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r + 3),
        from - math.pi / 2,
        .5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = _amber.withValues(alpha: math.sin(wave * math.pi) * idle),
      );
    }
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(key.value);
    // The key, with a tag that swings from its head.
    canvas
      ..drawRRect(
        RRect.fromLTRBR(-4.5, -24, 4.5, 24, const Radius.circular(2)),
        p..color = const Color(0xFF6D7886),
      )
      ..drawRRect(
        RRect.fromLTRBR(-11, -33, 13, 33, const Radius.circular(12)),
        p..color = const Color(0xFF120C20).withValues(alpha: .28),
      )
      ..drawRRect(
        RRect.fromLTRBR(-12, -34, 12, 32, const Radius.circular(12)),
        p..color = const Color(0xFF14101B),
      )
      ..drawRRect(
        RRect.fromLTRBR(-8.5, -30, 8.5, 28, const Radius.circular(9)),
        p..color = const Color(0xFF0A79AB),
      )
      ..drawRRect(
        RRect.fromLTRBR(-2.2, -26, 2.2, -10, const Radius.circular(2.2)),
        p..color = _cream,
      )
      ..drawCircle(const Offset(0, 19), 4.4, p..color = const Color(0xFF14101B));
    canvas
      ..translate(0, 19)
      ..rotate(
        -key.value * .9 +
            math.sin(time.value * 1.6) * .05 +
            (crank.isAnimating ? math.sin(crank.value * 60) * .12 : 0),
      );
    paintBlossomTag(canvas);
    canvas.restore();
    if (!ready) {
      final c = center + const Offset(-32, 30);
      canvas
        ..drawCircle(c, 14, p..color = _amber)
        ..drawRRect(
          RRect.fromLTRBR(c.dx - 6, c.dy - 2, c.dx + 6, c.dy + 7, const Radius.circular(2)),
          p..color = Hues.slipInk,
        )
        ..drawArc(
          Rect.fromCircle(center: c - const Offset(0, 2.5), radius: 4),
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = Hues.slipInk,
        );
    }
  }

  /// The tag on the key: a brass ring and the flower of the drivers.
  static void paintBlossomTag(Canvas canvas) {
    canvas
      ..drawCircle(
        const Offset(0, 6),
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFE9B949),
      )
      ..save()
      ..translate(0, 25);
    paintBlossom(canvas, 14, Flowers.morningGlory);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.ready != ready ||
      old.fuel != fuel ||
      old.center != center ||
      old.dark != dark ||
      old.hint != hint;
}
