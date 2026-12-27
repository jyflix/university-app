import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import 'coin_box.dart';
import 'gullak_art.dart';
import 'gullak_spot.dart';

/// The gullak on the wallet page, with a round window in its belly that shows the
/// coins. A drag shakes it: the coins tumble, and the phone ticks when they
/// knock.
class GullakView extends StatefulWidget {
  const GullakView({super.key, required this.balance});
  final int balance;

  /// Room for the pot and for a coin above it.
  static const height = 286.0;

  @override
  State<GullakView> createState() => _GullakViewState();
}

class _GullakViewState extends State<GullakView> with SingleTickerProviderStateMixin {
  static const _pot = 200.0;

  /// How far the shelf with the pot is above the bottom of the picture.
  static const _foot = 24.0;
  static const _most = 40;

  /// How many rupees one coin stands for. It is chosen once, so more money always
  /// means more coins.
  late final int _worth = const [
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
  ].firstWhere((v) => widget.balance / v <= 34, orElse: () => 1000);
  final _box = CoinBox(rx: _pot * .49, ry: _pot * .345, r: _pot * .053);
  late final Ticker _ticker = createTicker(_step);
  final _frame = ValueNotifier(0);

  /// The coins above the pot: for how many seconds each has been falling. A
  /// negative number is the time until it starts.
  final _falling = <double>[];
  Duration _last = Duration.zero;
  double _x = 0, _speed = 0, _push = 0;
  double _drag = 0;
  bool _held = false;
  bool _begun = false;
  double _sinceKnock = 1;
  double _still = 0;

  /// Whether the pot is still flying here from the desk in the room, or back.
  bool _away = false;

  int get _coins => math.min(_most, (widget.balance / _worth).round());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    final show = context.calm ? 0 : math.min(4, _coins);
    for (var i = 0; i < _coins - show; i++) {
      _box.add();
    }
    _box.settle();
    _drop(show, wait: .55);
  }

  @override
  void didUpdateWidget(GullakView old) {
    super.didUpdateWidget(old);
    if (widget.balance == old.balance) return;
    final have = _box.at.length + _falling.length;
    if (context.calm) {
      while (_box.at.length < _coins) {
        _box.add();
      }
      while (_box.at.length > _coins) {
        _box.removeTop();
      }
      _box.settle();
      _frame.value++;
    } else if (_coins > have) {
      _drop(_coins - have);
    } else {
      for (var i = have; i > _coins; i--) {
        _box.removeTop();
      }
      _wake();
    }
  }

  void _drop(int n, {double wait = 0}) {
    for (var i = 0; i < n; i++) {
      _falling.add(-wait - i * .13);
    }
    if (n > 0) _wake();
  }

  void _wake() {
    _still = 0;
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _step(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    if (dt == 0) return;
    // The pot follows the finger, or springs back to the middle.
    final before = _speed;
    if (_held) {
      // The farther it is pulled, the less it follows.
      final goal = 84 * math.atan(_drag / 84);
      _speed = (goal - _x) / dt;
      _x = goal;
    } else {
      _speed += (-_x * 260 - _speed * 13) * dt;
      _x += _speed * dt;
    }
    _push += (((_speed - before) / dt).clamp(-7000.0, 7000.0) - _push) * .5;

    for (var i = _falling.length - 1; i >= 0; i--) {
      _falling[i] += dt;
      if (_falling[i] >= _fall) {
        _falling.removeAt(i);
        _box.add(Offset((i.isEven ? 1 : -1) * 3.0, -_box.ry + _box.r * 1.4));
        Buzz.tick(context);
      }
    }
    var moving = false;
    for (var i = 0; i < 2; i++) {
      moving = _box.step(dt / 2, Offset(_push, 0)) || moving;
      _sinceKnock += dt / 2;
      if (_box.knock > 260 && _sinceKnock > .07 && _box.at.length > 1) {
        _sinceKnock = 0;
        Buzz.tick(context);
      }
    }
    _frame.value++;
    _still = moving || _held || _falling.isNotEmpty || _x.abs() > .2 || _speed.abs() > 2
        ? 0
        : _still + dt;
    if (_still > .4) {
      _x = _speed = _push = 0;
      _ticker.stop();
    }
  }

  static const _fall = .3;

  void _shake() {
    if (context.calm) return;
    _speed = 900;
    _wake();
  }

  void _letGo(double velocity) {
    _held = false;
    _drag = 0;
    _speed = velocity.clamp(-1400, 1400);
    _wake();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Your gullak. Each coin is ${Fmt.rupees(_worth)}.',
    hint: 'Shakes it',
    onTap: _shake,
    child: GestureDetector(
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      onTap: _shake,
      onHorizontalDragStart: (_) {
        if (context.calm) return;
        _held = true;
        _drag = _x;
        _wake();
      },
      onHorizontalDragUpdate: (d) => _drag += d.delta.dx,
      onHorizontalDragEnd: (d) => _letGo(d.velocity.pixelsPerSecond.dx),
      onHorizontalDragCancel: () => _letGo(0),
      child: RepaintBoundary(
        child: SizedBox(
          height: GullakView.height,
          child: CustomPaint(
            painter: _GullakPainter(this, context.hues.dark, _frame),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: _foot),
                child: SizedBox.fromSize(
                  size: gullakSize(_pot),
                  child: GullakSpot(
                    tone: _tone(context.hues.dark),
                    onAway: (away) {
                      _away = away;
                      _frame.value++;
                    },
                    draw: _draw,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  static Color Function(Color) _tone(bool dark) =>
      dark ? (c) => Color.lerp(c, const Color(0xFF1B1533), .14)! : (c) => c;

  /// Draws the pot with its window [open] so far, 0 to 1. When the window is
  /// closed, the pot has the painted band that it shows in the room.
  void _draw(Canvas canvas, double size, double open, Color Function(Color) on) {
    const h = _pot;
    canvas
      ..save()
      ..scale(size / h)
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, -h * 1.02), width: h * .2, height: h * .16),
        Paint()..color = on(clayDark),
      );
    final body = gullakPath(h);
    canvas
      ..drawPath(body, Paint()..color = on(clay))
      ..save()
      ..clipPath(body)
      ..drawOval(
        const Rect.fromLTWH(h * .1, -h * 1.08, h * .9, h * 1.3),
        Paint()..color = on(clayDark).withValues(alpha: .5),
      )
      ..drawOval(
        const Rect.fromLTWH(-h * .46, -h * .93, h * .3, h * .16),
        Paint()..color = on(clayLight).withValues(alpha: .7),
      );
    if (open < 1) paintGullakBand(canvas, h, (c) => on(c).withValues(alpha: 1 - open));
    final white = Paint()..color = on(const Color(0xFFFFF4E2)).withValues(alpha: open);
    for (var i = -7; i <= 7; i++) {
      canvas.drawCircle(
        Offset(i * h * .075, -h * (.13 + .55 * math.sqrt(math.max(0, 1 - i * i / 62)))) -
            const Offset(0, h * .145),
        h * .012,
        white,
      );
    }
    canvas.restore();
    paintGullakSlot(canvas, h, on);
    if (open > 0) _window(canvas, open, on);
    canvas.restore();
  }

  void _window(Canvas canvas, double open, Color Function(Color) on) {
    final hole = Rect.fromCenter(
      center: const Offset(0, -_pot * .4),
      width: _box.rx * 2 * open,
      height: _box.ry * 2 * open,
    );
    canvas
      ..drawOval(hole.inflate(6 * open), Paint()..color = on(clayLight))
      ..drawOval(hole.inflate(1.5 * open), Paint()..color = on(clayDark))
      ..drawOval(hole, Paint()..color = on(const Color(0xFF4A1E14)))
      ..save()
      ..clipPath(Path()..addOval(hole))
      ..drawOval(hole.shift(const Offset(0, 10)), Paint()..color = on(const Color(0xFF5C281A)))
      ..translate(hole.center.dx, hole.center.dy);
    for (var i = 0; i < _box.at.length; i++) {
      paintCoin(canvas, _box.at[i], _box.r, on, turn: _box.turn[i], silver: i % 4 == 3);
    }
    canvas.restore();
  }
}

class _GullakPainter extends CustomPainter {
  _GullakPainter(this.s, this.dark, Listenable frame) : super(repaint: frame);
  final _GullakViewState s;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final on = _GullakViewState._tone(dark);
    const h = _GullakViewState._pot;
    final floor = size.height - _GullakViewState._foot;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(0, floor, size.width, floor + 13, const Radius.circular(4)),
        Paint()..color = on(const Color(0xFFBE7A4B)),
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          0,
          floor + 7,
          size.width,
          floor + 13,
          bottomLeft: const Radius.circular(4),
          bottomRight: const Radius.circular(4),
        ),
        Paint()..color = on(const Color(0xFF9A5B36)),
      )
      ..drawRect(
        Rect.fromLTRB(28, floor + 13, 40, floor + 24),
        Paint()..color = on(const Color(0xFF74402A)),
      )
      ..drawRect(
        Rect.fromLTRB(size.width - 40, floor + 13, size.width - 28, floor + 24),
        Paint()..color = on(const Color(0xFF74402A)),
      );
    if (s._away) return;
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(size.width / 2 + s._x, floor), width: h * .8, height: 9),
        Paint()..color = const Color(0xFF1C1030).withValues(alpha: .22),
      )
      ..save()
      ..translate(size.width / 2 + s._x, floor)
      ..rotate((s._x * .0016 + s._speed * .00005).clamp(-.16, .16));

    // Coins on their way down, gone once they pass the slot.
    for (final t in s._falling) {
      if (t < 0) continue;
      final k = t / _GullakViewState._fall;
      canvas
        ..save()
        ..clipRect(const Rect.fromLTRB(-40, -h * 2, 40, -h * .795))
        ..translate(0, -h * 1.21 + h * .47 * k * k)
        ..scale(math.cos(k * 5).abs().clamp(.2, 1), 1);
      paintCoin(canvas, Offset.zero, s._box.r * 1.1 * math.min(1, .3 + k * 4), on);
      canvas.restore();
    }
    s._draw(canvas, h, 1, on);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GullakPainter old) => old.dark != dark;
}
