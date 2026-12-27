import 'dart:math' as math;

import '../../../core/core.dart';

/// Paints the switch of one [supply] in a box 100 wide and 150 high: a valve
/// for water, a lever for power, a router for Wi-Fi. [on] goes from 1 to 0
/// while it is turned off.
void paintSupply(Canvas canvas, Supply supply, IndoorLight light, double on, double time) {
  final b = _Mains(canvas, light, on.clamp(0, 1), time);
  switch (supply) {
    case Supply.water:
      b.valve();
    case Supply.power:
      b.lever();
    case Supply.wifi:
      b.router();
  }
}

class _Mains {
  _Mains(this.c, this.light, this.on, this.t);
  final Canvas c;
  final IndoorLight light;
  final double on;
  final double t;

  static const _steel = Color(0xFF8E9BB0),
      _steelLight = Color(0xFFC3CCD8),
      _iron = Color(0xFF3B3350),
      _red = Color(0xFFD9482B);

  Paint _fill(Color color) => Paint()..color = light.on(color);
  Paint _line(Color color, double width) => Paint()
    ..color = light.on(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  void _box(double l, double t, double r, double b, double radius, Color color) =>
      c.drawRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)), _fill(color));

  /// A pipe with a red wheel on it, and a glass to see whether it runs.
  void valve() {
    _box(39, -2, 61, 152, 0, _steel);
    _box(43, -2, 48, 152, 0, _steelLight);
    for (final y in [82.0, 126.0]) {
      _box(33, y, 67, y + 8, 2, const Color(0xFF6E7B90));
    }
    final glass = RRect.fromLTRBR(37, 90, 63, 126, const Radius.circular(2));
    c
      ..drawRRect(glass, _fill(const Color(0xFFDDEFF6)))
      ..save()
      ..clipRRect(glass);
    // The glass is full while the water runs. Turned off, the level sinks and
    // only drops still fall.
    final top = 90 + 36 * (1 - on);
    c.drawRect(Rect.fromLTRB(37, top, 63, 126), _fill(const Color(0xFF7CC4EA)));
    if (on > .05) {
      for (var i = 0; i < 4; i++) {
        final y = 86 + (t * 46 * on + i * 11) % 44;
        c.drawLine(
          Offset(43 + i * 4.6, y),
          Offset(43 + i * 4.6, y + 7),
          _line(const Color(0xFFC9E8F7), 2.2),
        );
      }
    } else {
      final fall = (t / 1.9) % 1;
      if (fall < .5) {
        c.drawOval(
          Rect.fromCenter(center: Offset(50, 91 + fall * fall * 130), width: 3.6, height: 5.4),
          _fill(const Color(0xFF7CC4EA)),
        );
      }
    }
    c.restore();
    _box(35, 32, 65, 70, 7, const Color(0xFF6E7B90));
    // The wheel.
    c
      ..save()
      ..translate(50, 50)
      ..rotate((1 - on) * 5.4);
    final spoke = _line(_red, 5);
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      c.drawLine(Offset.zero, Offset(math.cos(a), math.sin(a)) * 25, spoke);
    }
    c
      ..drawCircle(Offset.zero, 27, _line(const Color(0xFFA8321B), 9))
      ..drawCircle(Offset.zero, 27.6, _line(_red, 6))
      ..drawCircle(Offset.zero, 8, _fill(const Color(0xFFA8321B)))
      ..drawCircle(Offset.zero, 4, _fill(const Color(0xFFF2B083)))
      // One mark on the rim, to see it turn.
      ..drawCircle(const Offset(0, -27.6), 3.4, _fill(const Color(0xFFFFF4E2)))
      ..restore();
  }

  /// A knife switch with a bulb over it.
  void lever() {
    if (on > .9) {
      c.drawCircle(
        const Offset(50, 24),
        27,
        Paint()..color = const Color(0xFFFFE28A).withValues(alpha: .34 + .04 * math.sin(t * 9)),
      );
    }
    c.drawCircle(
      const Offset(50, 24),
      16,
      on > .9 ? (Paint()..color = const Color(0xFFFFE28A)) : _fill(const Color(0xFFBDB8C6)),
    );
    c.drawPath(
      Path()
        ..moveTo(45, 28)
        ..lineTo(47, 20)
        ..lineTo(50, 26)
        ..lineTo(53, 20)
        ..lineTo(55, 28),
      _line(on > .9 ? const Color(0xFFE08A1E) : const Color(0xFF7D7790), 2),
    );
    _box(43, 37, 57, 47, 2, const Color(0xFF6E7B90));
    _box(24, 56, 76, 144, 6, _iron);
    _box(28, 60, 72, 140, 4, const Color(0xFF4A4163));
    for (final x in [42.0, 58.0]) {
      c.drawLine(Offset(x, 66), Offset(x, 80), _line(const Color(0xFFB06A36), 4.6));
    }
    _box(41, 122, 59, 134, 3, const Color(0xFFB06A36));
    // The blade falls out to the right.
    c
      ..save()
      ..translate(50, 128)
      ..rotate((1 - on) * 1.12)
      ..drawLine(Offset.zero, const Offset(0, -56), _line(const Color(0xFFE0A063), 7.4))
      ..drawLine(const Offset(-1.6, -4), const Offset(-1.6, -52), _line(const Color(0xFFF6C88F), 2))
      ..drawLine(const Offset(0, -56), const Offset(0, -76), _line(const Color(0xFFA8321B), 14))
      ..drawLine(const Offset(-1.4, -57), const Offset(-1.4, -75), _line(_red, 9))
      ..drawCircle(Offset.zero, 5, _fill(_steelLight))
      ..restore();
    // A spark where it lets go.
    if (on > .55 && on < .97) {
      final p = Paint()
        ..color = const Color(0xFFFFF1B8)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + on * 9;
        c.drawLine(
          Offset(53 + 4 * math.cos(a), 72 + 4 * math.sin(a)),
          Offset(53 + 12 * math.cos(a), 72 + 12 * math.sin(a)),
          p,
        );
      }
    }
  }

  /// A router on its shelf. Off, its plug lies beside the socket.
  void router() {
    for (final (x, tip) in [(30.0, 22.0), (70.0, 78.0)]) {
      c
        ..drawLine(Offset(x, 62), Offset(tip, 26), _line(_iron, 5))
        ..drawCircle(Offset(tip, 26), 3.4, _fill(_iron));
    }
    for (var i = 0; i < 3; i++) {
      final beat = (t * .9 - i * .28) % 1.3;
      final a = on < .5 ? 0.0 : (beat < 1 ? math.sin(beat * math.pi) : 0.0);
      if (a > .02) {
        c.drawArc(
          Rect.fromCircle(center: const Offset(50, 54), radius: 13.0 + i * 10),
          -math.pi * .78,
          math.pi * .56,
          false,
          _line(const Color(0xFF2F8A57), 4)..color = const Color(0xFF3FB97A).withValues(alpha: a),
        );
      }
    }
    _box(12, 60, 88, 84, 6, _iron);
    _box(12, 60, 88, 66, 4, const Color(0xFF574D73));
    for (var i = 0; i < 3; i++) {
      final lit = on > .5 && (i != 1 || (t * 3).floor().isEven);
      c.drawCircle(
        Offset(26.0 + i * 11, 75),
        2.8,
        lit ? (Paint()..color = const Color(0xFF59D3A2)) : _fill(const Color(0xFF6F6880)),
      );
    }
    _box(8, 84, 92, 89, 1.5, const Color(0xFFC07F4C));
    // Socket, plug and cable.
    _box(33, 108, 67, 142, 5, const Color(0xFFFFF4E2));
    _box(36, 111, 64, 139, 4, const Color(0xFFE9DDCB));
    for (final x in [45.0, 55.0]) {
      c.drawCircle(Offset(x, 125), 2.6, _fill(_iron));
    }
    final out = 1 - on, plug = Offset(50 + 33 * out, 125 + 13 * out);
    c.drawPath(
      Path()
        ..moveTo(66, 84)
        ..cubicTo(88 + 8 * out, 96, plug.dx + 4, 100, plug.dx, plug.dy - 8),
      _line(const Color(0xFF574D73), 3.4),
    );
    if (out > .1) {
      for (final x in [-4.0, 4.0]) {
        c.drawLine(plug + Offset(-10, x), plug + Offset(-17, x), _line(_steelLight, 2.6));
      }
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: plug, width: 21, height: 19),
        const Radius.circular(6),
      ),
      _fill(const Color(0xFF574D73)),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: plug.translate(-2, -2), width: 13, height: 11),
        const Radius.circular(4),
      ),
      _fill(const Color(0xFF7A6FB5)),
    );
  }
}

/// The wall of the cellar with the steel cabinet the switches are in.
class MainsWallPainter extends CustomPainter {
  MainsWallPainter(this.light, this.cabinet);
  final IndoorLight light;
  final Rect cabinet;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFF6E8246)));
    final brick = Paint()..color = light.wall(const Color(0xFF5F723B));
    for (var row = 0; row * 26 < size.height; row++) {
      for (var x = row.isEven ? -20.0 : 24.0; x < size.width; x += 88) {
        if ((row * 7 + x ~/ 88 * 3) % 5 > 1) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, row * 26 + 6, 60, 13), const Radius.circular(2)),
          brick,
        );
      }
    }
    final box = RRect.fromRectAndRadius(cabinet, const Radius.circular(14));
    canvas
      ..drawRRect(box.shift(const Offset(0, 6)), p..color = const Color(0x33101820))
      ..drawRRect(box, p..color = light.on(const Color(0xFFD5DBE2)))
      ..drawRRect(box.deflate(6), p..color = light.on(const Color(0xFFEEF1F4)));
    for (final o in [
      cabinet.topLeft + const Offset(13, 13),
      cabinet.topRight + const Offset(-13, 13),
      cabinet.bottomLeft + const Offset(13, -13),
      cabinet.bottomRight + const Offset(-13, -13),
    ]) {
      canvas.drawCircle(o, 2.6, p..color = light.on(const Color(0xFF8E9BB0)));
    }
    for (var i = 1; i < 3; i++) {
      final x = cabinet.left + cabinet.width * i / 3;
      canvas.drawLine(
        Offset(x, cabinet.top + 18),
        Offset(x, cabinet.bottom - 18),
        Paint()
          ..strokeWidth = 1.4
          ..color = light.on(const Color(0xFFC3CCD8)),
      );
    }
  }

  @override
  bool shouldRepaint(MainsWallPainter old) => old.light != light || old.cabinet != cabinet;
}
