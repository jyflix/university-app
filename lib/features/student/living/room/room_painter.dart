import '../../../../core/core.dart';
import 'room_look.dart';

/// Draws the parts of the room that do not move: walls, floor and furniture. The
/// window is left open, because the view is drawn behind it.
class RoomPainter extends CustomPainter {
  RoomPainter(this.look, this.light, this.plan);
  final RoomLook look;
  final RoomLight light;
  final RoomPlan plan;

  static const _wood = Color(0xFF9A5B36),
      _woodDark = Color(0xFF74402A),
      _woodLight = Color(0xFFBE7A4B);
  static const _teal = Color(0xFF23857E), _tealDark = Color(0xFF17635F);
  static const _cream = Color(0xFFFFF4E2);

  @override
  void paint(Canvas canvas, Size size) {
    _walls(canvas, plan);
    _window(canvas, plan);
    _door(canvas, plan);
    _floor(canvas, plan);
    _bunk(canvas, plan);
    _desk(canvas, plan);
    _shelf(canvas, plan);
  }

  void _walls(Canvas canvas, RoomPlan p) {
    final open = p.window;
    final wall = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & p.size)
      ..addRect(open);
    canvas.drawPath(wall, Paint()..color = light.wall);

    // The lower part of the wall, in the darker oil paint common in hostels.
    final y = p.floor - 88 * p.u;
    final dado = light.on(const Color(0xFFF0AE76), .12);
    canvas
      ..drawRect(Rect.fromLTRB(0, y, p.w, p.floor), Paint()..color = dado)
      ..drawRect(
        Rect.fromLTRB(0, y - 3, p.w, y),
        Paint()..color = light.on(const Color(0xFFB8573A), .12),
      );

    if (light.night < .5) _sunbeam(canvas, p);
    if (light.lamp * light.night > .02) {
      final c = p.lampHead + Offset(4, 20 * p.u);
      final r = 165 * p.u + 30;
      canvas.drawPath(
        wall,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFC46B).withValues(alpha: .62 * light.lamp * light.night),
              const Color(0xFFFFB152).withValues(alpha: .24 * light.lamp * light.night),
              const Color(0x00FFB152),
            ],
            stops: const [0, .5, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  /// The patch of sunlight that falls through the window. It moves from one side
  /// of the room to the other in the course of the day.
  void _sunbeam(Canvas canvas, RoomPlan p) {
    final day = ((look.hour - sunrise) / (sunset - sunrise)).clamp(0.0, 1.0);
    final lean = (.5 - day) * 150 * p.u;
    final at = p.window.center.dx + lean;
    final half = p.window.width * .46;
    final strength = (1 - light.night) * (.2 + light.sky.glow * .25) * (light.dark ? .6 : 1);
    final beam = Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: strength);
    for (final s in const [-1.0, 0.0]) {
      final l = at + s * half + 2, r = at + (s + 1) * half - 2;
      canvas.drawPath(
        Path()
          ..moveTo(l, p.floor - 80 * p.u)
          ..lineTo(r, p.floor - 80 * p.u)
          ..lineTo(r + lean * .16, p.floor)
          ..lineTo(l + lean * .16, p.floor)
          ..close(),
        beam,
      );
    }
  }

  void _window(Canvas canvas, RoomPlan p) {
    final r = p.window, u = p.u;
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..color = light.on(_cream, .4);
    canvas
      ..drawRect(r.inflate(2 * u), frame)
      ..drawRect(
        r.inflate(5.5 * u),
        frame
          ..strokeWidth = 1.6 * u
          ..color = light.on(const Color(0xFFD8B58C), .4),
      );
    final bar = Paint()
      ..strokeWidth = 1.8 * u
      ..color = light.on(const Color(0xFF6B4A3E), .2);
    for (var i = 1; i < 6; i++) {
      final x = r.left + r.width * i / 6;
      if (i != 3) canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), bar);
    }
    canvas
      ..drawRect(
        Rect.fromCenter(center: r.center, width: 5 * u, height: r.height),
        Paint()..color = light.on(_cream, .4),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          r.left - 11 * u,
          r.bottom + 2 * u,
          r.right + 11 * u,
          r.bottom + 8 * u,
          Radius.circular(2 * u),
        ),
        Paint()..color = light.on(_cream, .6),
      )
      ..drawRect(
        Rect.fromLTRB(r.left - 8 * u, r.bottom + 8 * u, r.right + 8 * u, r.bottom + 10 * u),
        Paint()..color = light.on(const Color(0xFFD08E5E), .4),
      );
  }

  void _door(Canvas canvas, RoomPlan p) {
    final r = p.door, u = p.u;
    canvas
      ..drawRect(
        Rect.fromLTRB(r.left - 6 * u, r.top - 6 * u, p.w, r.bottom),
        Paint()..color = light.on(_cream),
      )
      ..drawRect(Rect.fromLTRB(r.left, r.top, p.w, r.bottom), Paint()..color = light.on(_teal))
      ..drawRRect(
        RRect.fromLTRBR(
          r.left + 8 * u,
          r.top + 12 * u,
          p.w + 20,
          r.top + 78 * u,
          Radius.circular(2 * u),
        ),
        Paint()..color = light.on(_tealDark),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          r.left + 8 * u,
          r.top + 98 * u,
          p.w + 20,
          r.bottom - 10 * u,
          Radius.circular(2 * u),
        ),
        Paint()..color = light.on(_tealDark),
      )
      ..drawCircle(
        Offset(r.left + 7 * u, r.top + 88 * u),
        3 * u,
        Paint()..color = light.on(const Color(0xFFF2C14E)),
      );
  }

  void _floor(Canvas canvas, RoomPlan p) {
    final h = p.size.height;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, p.floor, p.w, h),
        Paint()..color = light.on(const Color(0xFF6F9088), .1),
      )
      ..drawRect(
        Rect.fromLTRB(0, p.floor - 5 * p.u, p.w, p.floor),
        Paint()..color = light.on(const Color(0xFF8A3E2C), .1),
      );
    final joint = Paint()
      ..strokeWidth = 1.2
      ..color = light.on(const Color(0xFF587A72), .1);
    canvas.drawLine(Offset(0, p.floor + 15), Offset(p.w, p.floor + 15), joint);
    for (var i = -4; i <= 4; i++) {
      canvas.drawLine(Offset(p.w / 2 + i * 62, p.floor), Offset(p.w / 2 + i * 92, h), joint);
    }
    _rug(canvas, p);
  }

  /// A dhurrie, a striped cotton rug. The lower edge of the picture cuts it off.
  void _rug(Canvas canvas, RoomPlan p) {
    final y = p.floor + 14, h = p.size.height;
    final l = p.w * .41, r = p.w * .76;
    Path band(double a, double b) => Path()
      ..moveTo(l + (r - l) * a, y)
      ..lineTo(l + (r - l) * b, y)
      ..lineTo(l - 14 + (r - l + 28) * b, h)
      ..lineTo(l - 14 + (r - l + 28) * a, h)
      ..close();
    canvas.drawPath(band(0, 1), Paint()..color = light.on(const Color(0xFFD64528), .3));
    final cream = Paint()..color = light.on(_cream, .3);
    final gold = Paint()..color = light.on(const Color(0xFFF2B21E), .3);
    for (final (a, b, c) in [
      (.05, .08, cream),
      (.14, .24, gold),
      (.3, .33, cream),
      (.67, .7, cream),
      (.76, .86, gold),
      (.92, .95, cream),
    ]) {
      canvas.drawPath(band(a, b), c);
    }
  }

  /// A picture of a gulmohar tree. It hangs where the bills hang when there are
  /// some.
  void _print(Canvas canvas, RoomPlan p) {
    final u = p.u;
    canvas
      ..save()
      ..translate(p.pin.dx, p.pin.dy + 19 * u)
      ..rotate(-.035)
      ..drawRect(
        Rect.fromCenter(center: Offset.zero, width: 36 * u, height: 43 * u),
        Paint()..color = light.on(const Color(0xFFFFF4E2), .1),
      )
      ..drawCircle(
        Offset(0, -4 * u),
        11 * u,
        Paint()..color = light.on(const Color(0xFFE5391C), .1),
      )
      ..drawCircle(
        Offset(7 * u, -1 * u),
        7 * u,
        Paint()..color = light.on(const Color(0xFFF2663A), .1),
      )
      ..drawRect(
        Rect.fromLTWH(-1.2 * u, 2 * u, 2.4 * u, 12 * u),
        Paint()..color = light.on(const Color(0xFF6B4A3E), .1),
      )
      ..restore();
  }

  void _bunk(Canvas canvas, RoomPlan p) {
    final u = p.u, x = p.post;
    final steel = Paint()..color = light.on(_teal, .25);
    final shade = Paint()..color = light.on(_tealDark, .15);
    void tube(Rect r, [Paint? c]) =>
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(2.6 * u)), c ?? steel);

    // The dark under each bed gives them weight.
    canvas
      ..drawRect(
        Rect.fromLTRB(0, p.upperBed + 16 * u, x, p.upperBed + 27 * u),
        Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .16),
      )
      ..drawRect(
        Rect.fromLTRB(0, p.lowerBed + 16 * u, x, p.floor),
        Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .34),
      );
    _suitcase(canvas, p);
    if (look.bills == 0) _print(canvas, p);

    _mattress(canvas, p, p.lowerBed, const Color(0xFFE0452A), const Color(0xFFFFD9A0));
    _mattress(canvas, p, p.upperBed, const Color(0xFF4F7FD0), const Color(0xFFD7E5FA));

    for (final y in [p.upperBed, p.lowerBed]) {
      tube(Rect.fromLTRB(-10, y + 11 * u, x + 2, y + 17 * u), shade);
    }
    // Ladder on the near side.
    for (var i = 0; i < 4; i++) {
      tube(Rect.fromLTWH(x - 21 * u, p.floor - (20 + i * 23) * u, 19 * u, 3.6 * u), shade);
    }
    tube(Rect.fromLTRB(x - 24 * u, p.upperBed + 2 * u, x - 19.5 * u, p.floor + 9), shade);
    tube(Rect.fromLTRB(x - 3 * u, p.upperBed - 34 * u, x + 3.4 * u, p.floor + 12));
    canvas.drawCircle(Offset(x + .2 * u, p.upperBed - 35 * u), 4 * u, steel);
  }

  void _suitcase(Canvas canvas, RoomPlan p) {
    final u = p.u;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(14 * u, p.floor - 13 * u, 64 * u, p.floor + 7, Radius.circular(4 * u)),
        Paint()..color = light.on(const Color(0xFFC97B2E)),
      )
      ..drawRect(
        Rect.fromLTRB(24 * u, p.floor - 13 * u, 28 * u, p.floor + 7),
        Paint()..color = light.on(const Color(0xFF8E4F1C)),
      )
      ..drawRect(
        Rect.fromLTRB(50 * u, p.floor - 13 * u, 54 * u, p.floor + 7),
        Paint()..color = light.on(const Color(0xFF8E4F1C)),
      );
  }

  /// A mattress with its quilt pulled up and a pillow at the right end.
  void _mattress(Canvas canvas, RoomPlan p, double y, Color quilt, Color stripe) {
    final u = p.u, x = p.post - 3 * u;
    canvas
      ..drawRRect(
        RRect.fromLTRBAndCorners(-10, y, x, y + 14 * u, topRight: Radius.circular(5 * u)),
        Paint()..color = light.on(const Color(0xFFFFF4E2), .2),
      )
      ..drawRRect(
        RRect.fromLTRBR(x - 34 * u, y - 9 * u, x - 3 * u, y + 2.5 * u, Radius.circular(6 * u)),
        Paint()..color = light.on(const Color(0xFFFFFFFF), .25),
      );
    final cover = Path()
      ..moveTo(-10, y - 3 * u)
      ..lineTo(x - 46 * u, y - 3 * u)
      ..quadraticBezierTo(x - 39 * u, y - 2 * u, x - 39 * u, y + 4 * u)
      ..lineTo(x - 42 * u, y + 17 * u)
      ..lineTo(-10, y + 17 * u)
      ..close();
    canvas
      ..drawPath(cover, Paint()..color = light.on(quilt, .2))
      ..save()
      ..clipPath(cover);
    final line = Paint()..color = light.on(stripe, .2);
    canvas.drawRect(Rect.fromLTRB(-10, y + 11 * u, x, y + 13.4 * u), line);
    for (var i = 0; i < 9; i++) {
      final c = Offset(x - 52 * u - i * 13 * u, y + 4.5 * u);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - 3.4 * u)
          ..lineTo(c.dx + 3 * u, c.dy)
          ..lineTo(c.dx, c.dy + 3.4 * u)
          ..lineTo(c.dx - 3 * u, c.dy)
          ..close(),
        line,
      );
    }
    canvas.restore();
  }

  void _desk(Canvas canvas, RoomPlan p) {
    final u = p.u, d = p.desk;
    final foot = p.floor + 8;
    final wood = Paint()..color = light.on(_wood, .55);
    final dark = Paint()..color = light.on(_woodDark, .3);
    canvas
      ..drawRect(
        Rect.fromLTRB(d.left + 8 * u, d.bottom, d.right - 8 * u, p.floor),
        Paint()..color = const Color(0xFF2A1A3E).withValues(alpha: .2),
      )
      ..drawRect(Rect.fromLTRB(d.left + 7 * u, d.bottom, d.left + 14 * u, foot), dark)
      ..drawRect(Rect.fromLTRB(d.right - 58 * u, d.bottom, d.right - 6 * u, foot - 3), dark);
    for (var i = 0; i < 2; i++) {
      final r = Rect.fromLTWH(d.right - 55 * u, d.bottom + (4 + i * 25) * u, 46 * u, 21 * u);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(r, Radius.circular(2 * u)), wood)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: r.center, width: 13 * u, height: 3 * u),
            Radius.circular(2 * u),
          ),
          Paint()..color = light.on(const Color(0xFFF2C14E), .4),
        );
    }
    _bag(canvas, p);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(d, Radius.circular(1.6 * u)),
        Paint()..color = light.on(_woodLight, .75),
      )
      ..drawRect(Rect.fromLTRB(d.left, d.bottom - 1.8 * u, d.right, d.bottom), wood);
  }

  /// The student's bag under the desk.
  void _bag(Canvas canvas, RoomPlan p) {
    final u = p.u;
    final c = Offset(p.desk.left + 47 * u, p.floor + 5);
    final body = RRect.fromLTRBAndCorners(
      c.dx - 17 * u,
      c.dy - 38 * u,
      c.dx + 17 * u,
      c.dy,
      topLeft: Radius.circular(15 * u),
      topRight: Radius.circular(15 * u),
      bottomLeft: Radius.circular(4 * u),
      bottomRight: Radius.circular(4 * u),
    );
    canvas
      ..drawArc(
        Rect.fromCenter(center: Offset(c.dx, c.dy - 38 * u), width: 13 * u, height: 12 * u),
        3.14,
        3.14,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * u
          ..color = light.on(const Color(0xFF8A5A00), .3),
      )
      ..drawRRect(body, Paint()..color = light.on(const Color(0xFFF2B21E), .35))
      ..drawRRect(
        RRect.fromLTRBR(
          c.dx - 12 * u,
          c.dy - 19 * u,
          c.dx + 12 * u,
          c.dy - 4 * u,
          Radius.circular(4 * u),
        ),
        Paint()..color = light.on(const Color(0xFFD08F0A), .35),
      )
      ..drawRect(
        Rect.fromLTRB(c.dx - 12 * u, c.dy - 25 * u, c.dx + 12 * u, c.dy - 23 * u),
        Paint()..color = light.on(const Color(0xFFD08F0A), .35),
      );
  }

  void _shelf(Canvas canvas, RoomPlan p) {
    final u = p.u, s = p.shelf;
    final bracket = Paint()..color = light.on(_woodDark, .2);
    for (final x in [s.left + 7 * u, s.right - 10 * u]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, s.bottom)
          ..lineTo(x + 3.4 * u, s.bottom)
          ..lineTo(x + 3.4 * u, s.bottom + 8 * u)
          ..close(),
        bracket,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(s, Radius.circular(1.6 * u)),
      Paint()..color = light.on(_woodLight, .3),
    );

    var x = s.left + 5 * u;
    final limit = s.right - 24 * u;
    for (final (tone, height, thick, soon) in look.books) {
      final bw = (9 + thick * 8) * u, bh = (26 + height * 18) * u;
      if (x + bw > limit) break;
      final spine = Rect.fromLTWH(x, s.top - bh, bw, bh);
      // A little lighter than the first, so that two books of the same colour
      // side by side can be told apart.
      final color = x > s.left + 6 * u
          ? Color.lerp(Hues.toneSolid(tone), const Color(0xFFFFFFFF), .2)!
          : Hues.toneSolid(tone);
      // The due slip sticks out of the pages.
      final slip = Rect.fromLTWH(spine.center.dx - 3 * u, spine.top - 8 * u, 6 * u, 16 * u);
      canvas
        ..drawRect(slip, Paint()..color = light.on(const Color(0xFF9FDDBB), .5))
        ..drawRect(
          Rect.fromLTWH(slip.left, slip.top, slip.width, 4 * u),
          Paint()
            ..color = soon
                ? light.on(const Color(0xFFD42A1C), .5)
                : light.on(const Color(0xFF6FC097), .5),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(spine, Radius.circular(1.6 * u)),
          Paint()..color = light.on(color, .35),
        )
        ..drawRect(
          Rect.fromLTWH(spine.left, spine.top + 6 * u, bw, 2.2 * u),
          Paint()..color = light.on(_cream, .35),
        )
        ..drawRect(
          Rect.fromLTWH(spine.left, spine.bottom - 9 * u, bw, 2.2 * u),
          Paint()..color = light.on(_cream, .35),
        )
        ..drawRect(
          Rect.fromLTWH(spine.right - bw * .24, spine.top, bw * .24, bh),
          Paint()..color = const Color(0xFF1C1030).withValues(alpha: .16),
        );
      x = spine.right + 1.4 * u;
    }
    _plant(canvas, Offset(s.right - 12 * u, s.top), u);
  }

  /// A money plant in a painted tin, trailing off the shelf.
  void _plant(Canvas canvas, Offset at, double u) {
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * u
      ..strokeCap = StrokeCap.round
      ..color = light.on(const Color(0xFF2C6B43), .2);
    final trail = Path()
      ..moveTo(at.dx + 4 * u, at.dy - 13 * u)
      ..cubicTo(
        at.dx + 15 * u,
        at.dy - 16 * u,
        at.dx + 13 * u,
        at.dy + 6 * u,
        at.dx + 11 * u,
        at.dy + 24 * u,
      );
    canvas.drawPath(trail, stem);
    final leaf = Paint()..color = light.on(const Color(0xFF3F8A52), .25);
    final pale = Paint()..color = light.on(const Color(0xFF79B35E), .25);
    void one(double x, double y, double r, double turn, Paint c) {
      canvas
        ..save()
        ..translate(at.dx + x * u, at.dy + y * u)
        ..rotate(turn)
        ..drawPath(
          Path()
            ..moveTo(0, r * u)
            ..cubicTo(-r * 1.2 * u, r * .3 * u, -r * .8 * u, -r * u, 0, -r * .6 * u)
            ..cubicTo(r * .8 * u, -r * u, r * 1.2 * u, r * .3 * u, 0, r * u),
          c,
        )
        ..restore();
    }

    one(-6, -19, 6, 2.4, leaf);
    one(2, -24, 7, 3.1, pale);
    one(8, -17, 6, -2.2, leaf);
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        at.dx - 8 * u,
        at.dy - 14 * u,
        at.dx + 8 * u,
        at.dy,
        bottomLeft: Radius.circular(3 * u),
        bottomRight: Radius.circular(3 * u),
      ),
      Paint()..color = light.on(const Color(0xFF2F6FE0), .3),
    );
    canvas.drawRect(
      Rect.fromLTRB(at.dx - 8 * u, at.dy - 10 * u, at.dx + 8 * u, at.dy - 7.6 * u),
      Paint()..color = light.on(_cream, .3),
    );
    one(13, 4, 5, .5, pale);
    one(9, 14, 5, -.4, leaf);
    one(11, 26, 5, .1, pale);
  }

  @override
  bool shouldRepaint(RoomPainter old) =>
      old.look.still != look.still || old.light != light || old.plan != plan;
}
