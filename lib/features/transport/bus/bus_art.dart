import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// Length of the bus in the units it is drawn in. It is 100 tall, wheels
/// included, and faces right.
const busLength = 252.0;

/// Where the middle of the door is, from the back of the bus.
const busDoor = 213.0;
const _rear = 48.0, _front = 176.0, _wheel = 14.5;
const busYellow = Color(0xFFF2B21E);

/// Everything about a bus that can change from one frame to the next.
class BusState {
  const BusState({
    this.turn = 0,
    this.door = 0,
    this.bounce = 0,
    this.pitch = 0,
    this.lights = false,
    this.braking = false,
    this.blink = false,
    this.swing = 0,
  });

  /// Turns the wheels have made.
  final double turn;

  /// How far the door is open, 0 to 1.
  final double door;

  /// How far the body hangs below its place at rest, in the units of the bus,
  /// and how far its nose is tipped down, in radians.
  final double bounce;
  final double pitch;
  final bool lights;
  final bool braking;
  final bool blink;

  /// Angle at which the lemon hangs under the bumper, in radians.
  final double swing;
}

/// The campus bus from the side, large enough to know the people in it: the
/// driver at the wheel, riders in the windows, a door that folds.
class BusArt {
  BusArt(this.name, this.route) {
    _campus = _word(University.name, 7.6, const Color(0xFF1D5B8F), 640);
    _number = _word(name, 11, const Color(0xFFFFF4E2), 760);
    _board = _word(route, 6.2, const Color(0xFFFFC94D), 700);
  }

  /// The number painted on the bus, such as `GU 07`.
  final String name;
  final String route;
  late final TextPainter _campus, _number, _board;

  static TextPainter _word(String text, double size, Color color, double weight) => TextPainter(
    text: TextSpan(text: text, style: T.style(size, weight, width: 94, height: 1).tint(color)),
    textDirection: TextDirection.ltr,
  )..layout();

  void dispose() {
    _campus.dispose();
    _number.dispose();
    _board.dispose();
  }

  static final _body = Path()
    ..moveTo(0, 86)
    ..lineTo(0, 14)
    ..quadraticBezierTo(0, 0, 14, 0)
    ..lineTo(226, 0)
    ..quadraticBezierTo(240, 0, 244, 16)
    ..lineTo(251, 52)
    ..quadraticBezierTo(252, 57, 252, 62)
    ..lineTo(252, 82)
    ..quadraticBezierTo(252, 86, 248, 86)
    ..close();

  static final _screen = Path()
    ..moveTo(229, 13)
    ..lineTo(236, 13)
    ..quadraticBezierTo(239, 13, 240, 17)
    ..lineTo(247, 49)
    ..lineTo(229, 49)
    ..close();

  /// Paints the bus with its back at x 0 and its roof at y 0. A null among the
  /// [riders] is an empty seat.
  void paint(
    Canvas canvas,
    SkyTone tone,
    BusState s, {
    Face? driver,
    List<Face?> riders = const [],
    double time = 0,
  }) {
    final p = Paint();
    final yellow = tone.on(busYellow, .55);
    final cream = tone.on(const Color(0xFFFFF4E2), .55);
    final dark = tone.on(const Color(0xFF241C30));
    final lit = tone.night > .3 || s.lights;
    final glass = lit ? const Color(0xFFFFE4A3) : tone.on(const Color(0xFFBFE3F2));
    canvas
      ..drawOval(
        const Rect.fromLTRB(4, 95, 250, 105),
        p..color = const Color(0xFF120C20).withValues(alpha: .28),
      )
      ..save()
      ..translate(0, s.bounce)
      ..translate(126, 86)
      ..rotate(s.pitch)
      ..translate(-126, -86)
      ..drawPath(_body, p..color = yellow)
      ..save()
      ..clipPath(_body)
      ..drawRect(
        const Rect.fromLTRB(0, 0, 252, 6),
        p..color = Color.lerp(yellow, Colors.white, .38)!,
      )
      ..drawRect(const Rect.fromLTRB(0, 54, 252, 66), p..color = cream)
      ..drawRect(
        const Rect.fromLTRB(0, 71, 252, 90),
        p..color = Color.lerp(yellow, const Color(0xFF16143A), .24)!,
      )
      ..restore();
    // The rack on the roof, and what is tied to it.
    final rail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = dark;
    for (final (left, right, tall, color) in const [
      (58.0, 92.0, 14.0, Color(0xFF2B7A63)),
      (98.0, 120.0, 10.0, Color(0xFFC2542D)),
      (128.0, 150.0, 12.0, Color(0xFF7A5FB8)),
    ]) {
      final cloth = tone.on(color), strap = Color.lerp(cloth, Colors.white, .34)!;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          left,
          -tall,
          right,
          0,
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        p..color = cloth,
      );
      for (final x in [left + (right - left) * .28, left + (right - left) * .72]) {
        canvas.drawRect(Rect.fromLTRB(x - .8, -tall, x + .8, 0), p..color = strap);
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(48, 0)
        ..lineTo(48, -6)
        ..lineTo(160, -6)
        ..lineTo(160, 0)
        ..moveTo(85.3, -6)
        ..lineTo(85.3, 0)
        ..moveTo(122.6, -6)
        ..lineTo(122.6, 0),
      rail,
    );

    _windows(canvas, tone, glass, cream, riders, time);
    _cab(canvas, tone, glass, cream, dark, driver, time);
    _door(canvas, tone, glass, dark, yellow, s.door, lit);

    _campus.paint(canvas, Offset(112 - _campus.width / 2, 60 - _campus.height / 2));
    _number.paint(canvas, Offset(112 - _number.width / 2, 78.5 - _number.height / 2));
    canvas.drawRRect(
      RRect.fromLTRBR(192, 3.6, 233, 11.4, const Radius.circular(1.6)),
      p..color = const Color(0xFF241C30),
    );
    canvas
      ..save()
      ..clipRect(const Rect.fromLTRB(193, 3, 232, 12));
    _board.paint(canvas, Offset(212.5 - math.min(_board.width, 38) / 2, 7.6 - _board.height / 2));
    canvas.restore();

    // Arches, bumpers and lamps.
    for (final x in const [_rear, _front]) {
      canvas.drawPath(
        Path()
          ..addArc(Rect.fromCircle(center: Offset(x, 86), radius: 19.5), math.pi, math.pi)
          ..close(),
        p..color = dark,
      );
    }
    canvas
      ..drawRRect(RRect.fromLTRBR(240, 80, 255, 87, const Radius.circular(3)), p..color = dark)
      ..drawRRect(RRect.fromLTRBR(-3, 80, 10, 87, const Radius.circular(3)), p..color = dark)
      ..drawRRect(
        RRect.fromLTRBR(-.6, 67, 4, 77, const Radius.circular(2)),
        p..color = s.braking ? const Color(0xFFFF4634) : tone.on(const Color(0xFFB3261C)),
      )
      ..drawRRect(
        RRect.fromLTRBR(238, 60.5, 244, 64.5, const Radius.circular(2)),
        p..color = s.blink ? const Color(0xFFFFA62B) : tone.on(const Color(0xFFD9822B)),
      );
    if (s.braking) {
      canvas.drawCircle(
        const Offset(0, 72),
        13,
        p..color = const Color(0xFFFF4634).withValues(alpha: .22),
      );
    }
    const lamp = Offset(249, 72);
    if (lit) {
      canvas.drawPath(
        Path()
          ..moveTo(lamp.dx, lamp.dy - 4)
          ..lineTo(lamp.dx + 150, lamp.dy - 12)
          ..lineTo(lamp.dx + 150, lamp.dy + 25)
          ..lineTo(lamp.dx, lamp.dy + 5)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(lamp, lamp + const Offset(150, 0), [
            const Color(0x8CFFF0B8),
            const Color(0x00FFF0B8),
          ]),
      );
    }
    canvas
      ..drawCircle(lamp, 5.4, p..color = cream)
      ..drawCircle(
        lamp,
        3.9,
        p..color = lit ? const Color(0xFFFFF9E0) : tone.on(const Color(0xFFC9DCE4)),
      );
    _lemon(canvas, tone, s.swing);
    // The mirror.
    canvas
      ..drawLine(const Offset(245, 21), const Offset(253, 17), rail)
      ..drawRRect(
        RRect.fromLTRBR(250.5, 15, 255.5, 30, const Radius.circular(2.4)),
        p..color = dark,
      )
      ..restore();
    for (final x in const [_rear, _front]) {
      paintWheel(canvas, Offset(x, 85.5), _wheel, tone, s.turn);
    }
  }

  void _windows(
    Canvas canvas,
    SkyTone tone,
    Color glass,
    Color cream,
    List<Face?> riders,
    double time,
  ) {
    final p = Paint();
    const left = 10.0, wide = 36.6;
    for (var i = 0; i < 5; i++) {
      final pane = RRect.fromLTRBR(
        left + wide * i,
        14,
        left + wide * (i + 1) - 4,
        49,
        const Radius.circular(4.5),
      );
      canvas
        ..drawRRect(pane.inflate(1.5), p..color = cream)
        ..drawRRect(pane, p..color = glass)
        ..save()
        ..clipRRect(pane);
      // Every place has the back of a seat, taken or not.
      for (final (k, dx) in const [(0, 8.6), (1, 24.2)]) {
        final x = pane.left + dx;
        canvas.drawRRect(
          RRect.fromLTRBR(x - 7.4, 34, x + 7.4, 60, const Radius.circular(4)),
          p..color = tone.on(const Color(0xFF3E7FA6)).withValues(alpha: .55),
        );
        // The seats at the front fill first, so faces are near the driver.
        final who = (4 - i) * 2 + (1 - k);
        final face = riders.elementAtOrNull(who);
        if (face == null) continue;
        canvas
          ..save()
          ..translate(x, 52 + math.sin(time * 2.1 + who * 1.7) * .35)
          ..scale(.36)
          ..translate(-50, -100);
        final blink = (time + who * .83) % 4.1;
        paintFace(canvas, face, fine: false, lids: blink < .15 ? 1 : 0);
        canvas.restore();
      }
      // Two bars, and a streak of sky on the glass.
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
        ..drawRect(
          Rect.fromLTRB(pane.left, 24, pane.right, 25.3),
          p..color = cream.withValues(alpha: .8),
        )
        ..restore();
    }
  }

  void _cab(
    Canvas canvas,
    SkyTone tone,
    Color glass,
    Color cream,
    Color dark,
    Face? driver,
    double time,
  ) {
    final p = Paint();
    canvas
      ..drawPath(_screen, p..color = glass)
      ..save()
      ..clipPath(_screen);
    if (driver != null) {
      canvas
        ..save()
        ..translate(235.5, 57 + math.sin(time * 2.6) * .3)
        ..scale(.42)
        ..translate(-50, -100);
      paintFace(canvas, driver, fine: false, lids: time % 4.7 < .15 ? 1 : 0);
      canvas.restore();
    }
    canvas.restore();
    // A garland along the top of the windscreen, orange and yellow by turns.
    for (var i = 0; i < 7; i++) {
      final x = 229.5 + i * 1.9;
      canvas.drawCircle(
        Offset(x, 13.6 + math.sin(i / 6 * math.pi) * 2.6),
        1.5,
        p..color = tone.on(i.isEven ? const Color(0xFFF27A1A) : const Color(0xFFFFD23F)),
      );
    }
  }

  void _door(
    Canvas canvas,
    SkyTone tone,
    Color glass,
    Color dark,
    Color yellow,
    double open,
    bool lit,
  ) {
    const box = Rect.fromLTRB(200, 14, 226, 84);
    final p = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(3)),
      p..color = lit ? const Color(0xFF8A6A3C) : const Color(0xFF3A3148),
    );
    if (open > .01) {
      canvas
        ..drawRect(
          const Rect.fromLTRB(200, 66, 226, 70),
          p..color = tone.on(const Color(0xFFD9CDB8)),
        )
        ..drawRect(
          const Rect.fromLTRB(200, 76, 226, 80),
          p..color = tone.on(const Color(0xFFB9AC97)),
        )
        ..drawLine(
          const Offset(213, 18),
          const Offset(213, 66),
          Paint()
            ..strokeWidth = 2
            ..color = tone.on(const Color(0xFFFFD23F)),
        );
    }
    // Two leaves that fold flat against the sides.
    final w = ui.lerpDouble(12.6, 3.6, open)!;
    for (final left in const [true, false]) {
      final r = left
          ? Rect.fromLTRB(box.left, box.top, box.left + w, box.bottom)
          : Rect.fromLTRB(box.right - w, box.top, box.right, box.bottom);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        p..color = Color.lerp(yellow, const Color(0xFF16143A), .1 + open * .2)!,
      );
      if (w > 6) {
        canvas.drawRRect(
          RRect.fromLTRBR(r.left + 1.9, 18, r.right - 1.9, 68, const Radius.circular(2)),
          p..color = glass,
        );
      }
    }
  }

  /// The lemon and chillies on a thread that hang from the bumper, as a charm
  /// against bad luck.
  static void _lemon(Canvas canvas, SkyTone tone, double swing) {
    canvas
      ..save()
      ..translate(251.5, 86)
      ..rotate(swing);
    final p = Paint()
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF2E8B45));
    canvas
      ..drawLine(Offset.zero, const Offset(0, 5), p)
      ..drawLine(const Offset(-.6, 1.4), const Offset(-3, 4), p)
      ..drawLine(const Offset(.6, 1.4), const Offset(3, 4), p)
      ..drawCircle(const Offset(0, 6.4), 2.3, p..color = tone.on(const Color(0xFFFFD93B)))
      ..restore();
  }
}

/// One bus wheel. [turn] rolls it, in turns.
void paintWheel(Canvas canvas, Offset c, double r, SkyTone tone, double turn) {
  final p = Paint();
  canvas
    ..drawCircle(c, r, p..color = tone.on(const Color(0xFF241C30)))
    ..drawCircle(c, r * .6, p..color = tone.on(const Color(0xFFD9D3E2)))
    ..drawCircle(c, r * .44, p..color = tone.on(const Color(0xFFB4ACC2)))
    ..drawCircle(c, r * .17, p..color = tone.on(const Color(0xFF6D6480)));
  for (var i = 0; i < 6; i++) {
    final a = (turn + i / 6) * 2 * math.pi;
    canvas.drawCircle(
      c + Offset(math.cos(a), math.sin(a)) * r * .31,
      r * .065,
      p..color = tone.on(const Color(0xFF4B4260)),
    );
  }
}
