import 'dart:math' as math;

import '../../../core/core.dart';
import 'bus_art.dart';

/// The bus as four flat drawings that fit together at the corners, for walking
/// around it. The nose leans back, so the sides are not quite square.
class BusSides {
  BusSides(this.bus, this.route) {
    _campus = _word(University.name, 8.4, const Color(0xFF1D5B8F), 660);
    _number = _word(bus, 12, const Color(0xFFFFF4E2), 760);
    _plate = _word(bus, 9, Hues.slipInk, 760);
    _board = _word(route, 9, const Color(0xFFFFC94D), 720);
    _horn = _word('Horn please', 6.8, const Color(0xFF1D5B8F), 720);
  }
  final String bus;
  final String route;
  late final TextPainter _campus, _number, _plate, _board, _horn;

  static TextPainter _word(String text, double size, Color color, double weight) => TextPainter(
    text: TextSpan(text: text, style: T.style(size, weight, width: 94, height: 1).tint(color)),
    textDirection: TextDirection.ltr,
  )..layout();

  void dispose() {
    for (final p in [_campus, _number, _plate, _board, _horn]) {
      p.dispose();
    }
  }

  static final _flank = Path()
    ..moveTo(0, 86)
    ..lineTo(0, 3)
    ..lineTo(3, 0)
    ..lineTo(238, 0)
    ..lineTo(241.4, 3)
    ..lineTo(busLength, 86)
    ..close();
  static final _flankMirrored = _flank.transform(
    (Matrix4.identity()
          ..translateByDouble(busLength, 0, 0, 1)
          ..scaleByDouble(-1, 1, 1, 1))
        .storage,
  );
  static final _end = Path()
    ..addRRect(
      RRect.fromLTRBAndCorners(
        0,
        0,
        88,
        86,
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      ),
    );

  /// The outline of a [long] side, or of the front and the back, for shading it.
  static Path outlineOf(bool long, {bool mirrored = false}) =>
      long ? (mirrored ? _flankMirrored : _flank) : _end;

  static Color _yellow(SkyTone tone) => tone.on(busYellow, .55);
  static Color _cream(SkyTone tone) => tone.on(const Color(0xFFFFF4E2), .55);
  static Color _glass(SkyTone tone) =>
      tone.night > .3 ? const Color(0xFFFFE4A3) : tone.on(const Color(0xFFBFE3F2));
  static Color _dark(SkyTone tone) => tone.on(const Color(0xFF241C30));

  void _centred(Canvas canvas, TextPainter words, Offset at) =>
      words.paint(canvas, at - Offset(words.width / 2, words.height / 2));

  static void _stripes(Canvas canvas, SkyTone tone, double width) {
    final p = Paint();
    canvas
      ..drawRect(
        Rect.fromLTRB(0, 0, width, 6),
        p..color = Color.lerp(_yellow(tone), Colors.white, .38)!,
      )
      ..drawRect(Rect.fromLTRB(0, 54, width, 66), p..color = _cream(tone))
      ..drawRect(
        Rect.fromLTRB(0, 71, width, 90),
        p..color = Color.lerp(_yellow(tone), const Color(0xFF16143A), .24)!,
      );
  }

  /// One long side: the one with the door, or, when [mirrored], the one with the
  /// driver's window, which faces the other way.
  void paintSide(
    Canvas canvas,
    SkyTone tone, {
    bool mirrored = false,
    double door = 0,
    double aid = 0,
    double kick = 0,
    double turn = 0,
    Face? driver,
    bool braking = false,
  }) {
    final p = Paint();
    canvas.save();
    if (mirrored) {
      canvas.transform(
        (Matrix4.identity()
              ..translateByDouble(busLength, 0, 0, 1)
              ..scaleByDouble(-1, 1, 1, 1))
            .storage,
      );
    }
    canvas
      ..drawPath(_flank, p..color = _yellow(tone))
      ..save()
      ..clipPath(_flank);
    _stripes(canvas, tone, busLength);
    canvas.restore();
    for (var i = 0; i < 5; i++) {
      final pane = RRect.fromLTRBR(
        10 + 36.6 * i,
        14,
        42.6 + 36.6 * i,
        49,
        const Radius.circular(4.5),
      );
      canvas
        ..drawRRect(pane.inflate(1.5), p..color = _cream(tone))
        ..drawRRect(pane, p..color = _glass(tone))
        ..save()
        ..clipRRect(pane);
      for (final dx in const [8.6, 24.2]) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            pane.left + dx - 7.4,
            34,
            pane.left + dx + 7.4,
            60,
            const Radius.circular(4),
          ),
          p..color = tone.on(const Color(0xFF3E7FA6)).withValues(alpha: .55),
        );
      }
      if (!mirrored && i == 2) _aidBox(canvas, tone, aid);
      canvas
        ..drawPath(
          Path()
            ..moveTo(pane.left + 4, 49)
            ..lineTo(pane.left + 15, 14)
            ..lineTo(pane.left + 20, 14)
            ..lineTo(pane.left + 9, 49)
            ..close(),
          p..color = Colors.white.withValues(alpha: .16),
        )
        ..restore();
    }
    mirrored ? _driverDoor(canvas, tone, driver) : _doors(canvas, tone, door);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(245, 66, 251, 76, const Radius.circular(2.4)),
        p..color = _cream(tone),
      )
      ..drawRRect(
        RRect.fromLTRBR(0, 68, 3.4, 78, const Radius.circular(1.6)),
        p..color = braking ? const Color(0xFFFF4634) : tone.on(const Color(0xFFB3261C)),
      );
    for (final x in const [48.0, 176.0]) {
      canvas.drawPath(
        Path()
          ..addArc(Rect.fromCircle(center: Offset(x, 86), radius: 19.5), math.pi, math.pi)
          ..close(),
        p..color = _dark(tone),
      );
      // A kick squashes the tyre for a moment.
      canvas
        ..save()
        ..translate(x, 100)
        ..scale(1 + kick * .06, 1 - kick * .09);
      paintWheel(canvas, const Offset(0, -14.5), 14.5, tone, turn);
      canvas.restore();
    }
    canvas.restore();
    double u(double x) => mirrored ? busLength - x : x;
    _centred(canvas, _campus, Offset(u(112), 60));
    _centred(canvas, _number, Offset(u(112), 78.5));
  }

  static void _aidBox(Canvas canvas, SkyTone tone, double open) {
    final p = Paint();
    canvas
      ..save()
      ..translate(100, 46 - open * 7)
      ..rotate(math.sin(open * 9) * .1);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(-11, -16, 11, 1, const Radius.circular(2.5)),
        p..color = const Color(0xFF1B7F4C),
      )
      ..drawRRect(
        RRect.fromLTRBR(-4, -19, 4, -14, const Radius.circular(1.6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..color = const Color(0xFF125C36),
      )
      ..drawRect(const Rect.fromLTRB(-1.8, -13, 1.8, -2), p..color = Colors.white)
      ..drawRect(const Rect.fromLTRB(-5.5, -9.3, 5.5, -5.7), p)
      ..restore();
  }

  static void _doors(Canvas canvas, SkyTone tone, double open) {
    const box = Rect.fromLTRB(200, 14, 226, 84);
    final p = Paint();
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box.inflate(1.4), const Radius.circular(3)),
        p..color = _cream(tone),
      )
      ..drawRect(box, p..color = const Color(0xFF3A3148));
    if (open > .02) {
      canvas
        ..drawRect(
          const Rect.fromLTRB(200, 66, 226, 70),
          p..color = tone.on(const Color(0xFFD9CDB8)),
        )
        ..drawRect(
          const Rect.fromLTRB(200, 76, 226, 80),
          p..color = tone.on(const Color(0xFFB9AC97)),
        );
    }
    final w = 12.6 - 9 * open;
    for (final x in [box.left, box.right - w]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, box.top, x + w, box.bottom, const Radius.circular(2)),
        p..color = Color.lerp(_yellow(tone), const Color(0xFF16143A), .1)!,
      );
      if (w > 6) {
        canvas.drawRRect(
          RRect.fromLTRBR(x + 1.9, 18, x + w - 1.9, 68, const Radius.circular(2)),
          p..color = _glass(tone),
        );
      }
    }
  }

  static void _driverDoor(Canvas canvas, SkyTone tone, Face? driver) {
    final p = Paint();
    final pane = RRect.fromLTRBR(201, 14, 232, 48, const Radius.circular(4.5));
    canvas
      ..drawRRect(
        RRect.fromLTRBR(196, 9, 238, 84, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Color.lerp(_yellow(tone), const Color(0xFF16143A), .36)!,
      )
      ..drawRRect(pane.inflate(1.5), p..color = _cream(tone))
      ..drawRRect(pane, p..color = _glass(tone))
      ..save()
      ..clipRRect(pane);
    if (driver != null) {
      canvas
        ..translate(217, 53)
        ..scale(.4)
        ..translate(-50, -100);
      paintFace(canvas, driver, fine: false);
    }
    canvas
      ..restore()
      ..drawRRect(
        RRect.fromLTRBR(202, 50.4, 210, 52.8, const Radius.circular(1.2)),
        p..color = _dark(tone),
      );
  }

  void paintFront(Canvas canvas, SkyTone tone, {Face? driver, double lamps = 0}) {
    final p = Paint();
    _tyresBelow(canvas, tone);
    canvas
      ..drawPath(_end, p..color = _yellow(tone))
      ..save()
      ..clipPath(_end);
    _stripes(canvas, tone, 88);
    canvas.restore();
    canvas.drawRRect(
      RRect.fromLTRBR(16, 4, 72, 14.5, const Radius.circular(2)),
      p..color = const Color(0xFF241C30),
    );
    _centred(canvas, _board, const Offset(44, 9.4));
    final screen = RRect.fromLTRBAndCorners(
      7,
      18,
      81,
      49,
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas
      ..drawRRect(screen.inflate(1.8), p..color = _cream(tone))
      ..drawRRect(screen, p..color = _glass(tone))
      ..save()
      ..clipRRect(screen);
    if (driver != null) {
      // The driver sits on the right of the bus, which is on the left for
      // somebody who stands in front of it.
      canvas
        ..save()
        ..translate(26, 57)
        ..scale(.44)
        ..translate(-50, -100);
      paintFace(canvas, driver, fine: false);
      canvas.restore();
    }
    canvas
      ..drawOval(
        const Rect.fromLTRB(14, 45, 38, 56),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = const Color(0xFF241C30),
      )
      ..drawPath(
        Path()
          ..moveTo(48, 49)
          ..lineTo(60, 18)
          ..lineTo(68, 18)
          ..lineTo(56, 49)
          ..close(),
        p..color = Colors.white.withValues(alpha: .2),
      )
      ..restore();
    final wiper = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF241C30);
    canvas
      ..drawLine(const Offset(44, 49), const Offset(64, 42), wiper)
      ..drawLine(const Offset(18, 49), const Offset(38, 43), wiper);
    for (var i = 0; i < 17; i++) {
      final x = 8 + i * 4.5;
      canvas.drawCircle(
        Offset(x, 19 + math.sin(i / 16 * math.pi) * 8),
        2.5,
        p..color = tone.on(i.isEven ? const Color(0xFFF27A1A) : const Color(0xFFFFD23F)),
      );
    }
    for (final x in const [13.0, 75.0]) {
      if (lamps > 0) {
        canvas.drawCircle(
          Offset(x, 68),
          24,
          p..color = const Color(0xFFFFF0B8).withValues(alpha: .5 * lamps),
        );
      }
      canvas
        ..drawCircle(Offset(x, 68), 8, p..color = _cream(tone))
        ..drawCircle(
          Offset(x, 68),
          6,
          p..color = Color.lerp(tone.on(const Color(0xFFC9DCE4)), const Color(0xFFFFFBE6), lamps)!,
        )
        ..drawRRect(
          RRect.fromLTRBR(x - 5, 58, x + 5, 61.4, const Radius.circular(1.7)),
          p..color = tone.on(const Color(0xFFD9822B)),
        );
    }
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromLTRBR(27, 61.5 + i * 4, 61, 63.6 + i * 4, const Radius.circular(1)),
        p..color = _dark(tone),
      );
    }
    canvas
      ..drawRRect(RRect.fromLTRBR(-2, 79, 90, 88, const Radius.circular(3)), p..color = _dark(tone))
      ..drawRRect(
        RRect.fromLTRBR(28, 74.5, 60, 85.5, const Radius.circular(2)),
        p..color = _cream(tone),
      );
    _centred(canvas, _plate, const Offset(44, 80));
  }

  void paintBack(Canvas canvas, SkyTone tone, {bool braking = false, double swing = 0}) {
    final p = Paint();
    _tyresBelow(canvas, tone);
    canvas
      ..drawPath(_end, p..color = _yellow(tone))
      ..save()
      ..clipPath(_end);
    _stripes(canvas, tone, 88);
    canvas.restore();
    final pane = RRect.fromLTRBR(12, 13, 76, 40, const Radius.circular(5));
    canvas
      ..drawRRect(pane.inflate(1.6), p..color = _cream(tone))
      ..drawRRect(pane, p..color = _glass(tone))
      ..drawRect(const Rect.fromLTRB(43.3, 13, 44.7, 40), p..color = _cream(tone));
    _centred(canvas, _horn, const Offset(36, 60));
    for (final x in const [5.0, 83.0]) {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(x - 3, 68, x + 3, 78, const Radius.circular(2)),
          p..color = braking ? const Color(0xFFFF4634) : tone.on(const Color(0xFFB3261C)),
        )
        ..drawRRect(
          RRect.fromLTRBR(x - 3, 45, x + 3, 52, const Radius.circular(2)),
          p..color = tone.on(const Color(0xFFD9822B)),
        );
    }
    // The extinguisher in its bracket.
    final rail = Paint()
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = _dark(tone);
    canvas
      ..save()
      ..translate(69, 43)
      ..rotate(math.sin(swing * 10) * .16)
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          -6,
          5,
          6,
          31,
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
          bottomLeft: const Radius.circular(2),
          bottomRight: const Radius.circular(2),
        ),
        p..color = tone.on(const Color(0xFFD8301F), .7),
      )
      ..drawRect(const Rect.fromLTRB(-6, 14, 6, 21), p..color = _cream(tone))
      ..drawRect(const Rect.fromLTRB(-2.4, 1, 2.4, 6), p..color = _dark(tone))
      ..drawLine(const Offset(-2, 1), const Offset(-8, -1), rail)
      ..drawPath(
        Path()
          ..moveTo(2, 3)
          ..quadraticBezierTo(12, 4, 10, 18),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = _dark(tone),
      )
      ..restore()
      ..drawRRect(RRect.fromLTRBR(-2, 79, 90, 88, const Radius.circular(3)), p..color = _dark(tone))
      ..drawRRect(
        RRect.fromLTRBR(26, 69, 58, 80, const Radius.circular(2)),
        p..color = _cream(tone),
      );
    _centred(canvas, _plate, const Offset(42, 74.6));
  }

  static void _tyresBelow(Canvas canvas, SkyTone tone) {
    for (final x in const [4.0, 68.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, 74, x + 16, 100, const Radius.circular(5)),
        Paint()..color = _dark(tone),
      );
    }
  }
}
