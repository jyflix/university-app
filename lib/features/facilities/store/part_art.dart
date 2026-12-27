import 'dart:math' as math;

import '../../../core/core.dart';

/// What a spare part looks like, found by a word in its name. A part without a
/// drawing of its own is a small cardboard box.
enum PartLook {
  washer('washer', Size(30, 30)),
  tube('tube', Size(150, 13)),
  capacitor('capacitor', Size(26, 46)),
  hinge('hinge', Size(44, 38)),
  cable('cable', Size(58, 58)),
  element('element', Size(36, 74)),
  bolts('bolt', Size(50, 42)),
  box('', Size(48, 40));

  const PartLook(this._word, this.size);
  final String _word;

  /// Room it takes when it lies in a drawer.
  final Size size;

  static PartLook of(String part) => values.firstWhere((v) => part.toLowerCase().contains(v._word));
}

/// One part on the pale paper that lines the drawers, for the start of a row.
class PartPicture extends StatelessWidget {
  const PartPicture(this.part, {super.key, this.size = 48});
  final String part;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _PicturePainter(PartLook.of(part), IndoorLight.of(context)),
  );
}

class _PicturePainter extends CustomPainter {
  _PicturePainter(this.look, this.light);
  final PartLook look;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final tube = look == PartLook.tube, all = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(all, const Radius.circular(9)))
      ..drawRect(all, Paint()..color = light.on(drawerPaper));
    // A tube only fits across the corner, and not all of it.
    paintPart(
      canvas,
      look,
      all.center,
      light,
      scale: size.width / 48 * (tube ? 60 : 36) / look.size.longestSide,
      turn: tube ? -.78 : 0,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PicturePainter old) => old.look != look || old.light != light;
}

/// What the drawers are lined with.
const drawerPaper = Color(0xFFF3DDB4);

/// Paints one part around [c], [scale] times its natural size.
void paintPart(
  Canvas canvas,
  PartLook look,
  Offset c,
  IndoorLight light, {
  double scale = 1,
  double turn = 0,
}) {
  final p = Paint();
  Paint line(double w, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = light.on(color);
  Color on(int argb) => light.on(Color(argb));
  final shadow = const Color(0xFF1B1440).withValues(alpha: .2);
  canvas
    ..save()
    ..translate(c.dx, c.dy)
    ..rotate(turn)
    ..scale(scale);
  switch (look) {
    case PartLook.washer:
      canvas
        ..drawCircle(
          const Offset(1.5, 2.5),
          11,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..color = shadow,
        )
        ..drawCircle(Offset.zero, 10, line(9, const Color(0xFF3B3648)))
        ..drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 11.4),
          math.pi,
          1.3,
          false,
          line(2.4, const Color(0xFF7A7490)),
        );
    case PartLook.tube:
      final body = RRect.fromLTRBR(-70, -5, 70, 5, const Radius.circular(5));
      canvas
        ..drawRRect(body.shift(const Offset(1.5, 3)), p..color = shadow)
        ..drawRRect(body, p..color = on(0xFFFFFFFF))
        ..drawRect(const Rect.fromLTRB(-64, 1, 64, 5), p..color = on(0xFFD5E6F2));
      for (final s in const [-1.0, 1.0]) {
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(s * 66, 0), width: 11, height: 11),
              const Radius.circular(2),
            ),
            p..color = on(0xFFA9B5C1),
          )
          ..drawLine(Offset(s * 72, -2.6), Offset(s * 76, -2.6), line(1.7, const Color(0xFFD9A441)))
          ..drawLine(Offset(s * 72, 2.6), Offset(s * 76, 2.6), line(1.7, const Color(0xFFD9A441)));
      }
    case PartLook.capacitor:
      canvas
        ..drawPath(
          Path()
            ..moveTo(-4, -10)
            ..quadraticBezierTo(-6, -20, -10, -22),
          line(2.2, const Color(0xFFD8301F)),
        )
        ..drawPath(
          Path()
            ..moveTo(4, -10)
            ..quadraticBezierTo(5, -21, 10, -21),
          line(2.2, const Color(0xFF241C30)),
        )
        ..drawRRect(RRect.fromLTRBR(-9.5, -9, 14, 24, const Radius.circular(5)), p..color = shadow)
        ..drawRRect(
          RRect.fromLTRBR(-12, -12, 12, 21, const Radius.circular(5)),
          p..color = on(0xFF2F6DA8),
        )
        ..drawRRect(
          RRect.fromLTRBR(-12, -12, 12, -6, const Radius.circular(3)),
          p..color = on(0xFF1D4E7E),
        )
        ..drawRect(const Rect.fromLTRB(-12, 1, 12, 12), p..color = on(0xFFFFF4E2))
        ..drawRect(const Rect.fromLTRB(-8, 4, 5, 5.8), p..color = on(0xFF1D4E7E))
        ..drawRect(const Rect.fromLTRB(-8, 7.6, 1, 9.4), p);
    case PartLook.hinge:
      canvas
        ..drawRRect(
          RRect.fromLTRBR(-18.5, -13, 22, 19, const Radius.circular(3)),
          p..color = shadow,
        )
        ..drawRRect(
          RRect.fromLTRBR(-20, -16, 20, 16, const Radius.circular(3)),
          p..color = on(0xFFD9A441),
        )
        ..drawRect(const Rect.fromLTRB(-20, -16, 0, 16), p..color = on(0xFFE8BC63));
      for (final x in const [-12.0, 12.0]) {
        for (final y in const [-10.0, 0.0, 10.0]) {
          canvas.drawCircle(Offset(x, y), 2.2, p..color = on(0xFF7A5518));
        }
      }
      for (var i = 0; i < 5; i++) {
        canvas.drawRRect(
          RRect.fromLTRBR(-4, -18.4 + i * 7.4, 4, -12 + i * 7.4, const Radius.circular(2)),
          p..color = on(i.isEven ? 0xFFF3D28C : 0xFFB98429),
        );
      }
    case PartLook.cable:
      canvas.drawCircle(
        const Offset(2, 3),
        19,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..color = shadow,
      );
      for (final r in const [23.0, 19.4, 15.8]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset((r - 19) * .3, 0), width: r * 2, height: r * 1.94),
          line(3.2, r == 19.4 ? const Color(0xFF2C8A8A) : const Color(0xFF39A9A6)),
        );
      }
      canvas
        ..drawRect(const Rect.fromLTRB(-3.4, -27, 3.4, -11), p..color = on(0xFF241C30))
        ..drawPath(
          Path()
            ..moveTo(14, 12)
            ..quadraticBezierTo(24, 16, 23, 24),
          line(3.2, const Color(0xFF39A9A6)),
        )
        ..drawRRect(
          RRect.fromLTRBR(18, 21, 28, 31, const Radius.circular(1.6)),
          p..color = on(0xFFFFF4E2),
        );
    case PartLook.element:
      final coil = Path()
        ..moveTo(-8, -28)
        ..lineTo(-8, 24);
      coil
        ..arcToPoint(const Offset(8, 24), radius: const Radius.circular(8), clockwise: false)
        ..lineTo(8, -28);
      canvas
        ..drawPath(
          coil.shift(const Offset(2, 3)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = shadow,
        )
        ..drawPath(coil, line(6.4, const Color(0xFFB4663A)))
        ..drawPath(coil.shift(const Offset(-1.2, 0)), line(1.6, const Color(0xFFE9A27A)))
        ..drawRRect(
          RRect.fromLTRBR(-16, -32, 16, -22, const Radius.circular(3)),
          p..color = on(0xFFA9B5C1),
        )
        ..drawRect(const Rect.fromLTRB(-9.6, -37, -6.4, -31), p..color = on(0xFFD9A441))
        ..drawRect(const Rect.fromLTRB(6.4, -37, 9.6, -31), p);
    case PartLook.bolts:
      canvas
        ..drawRect(const Rect.fromLTRB(-20, -14, 24, 21), p..color = shadow)
        ..drawRect(const Rect.fromLTRB(-23, -18, 23, 18), p..color = on(0xFFC98B4E))
        ..drawRect(const Rect.fromLTRB(-20, -15, 20, 15), p..color = on(0xFF8A5A2C));
      for (var i = 0; i < 12; i++) {
        final at = Offset(-15 + (i % 4) * 10 + (i ~/ 4 % 2) * 3, -9.0 + (i ~/ 4) * 9);
        canvas
          ..drawPath(
            Path()..addPolygon([
              for (var k = 0; k < 6; k++) at + Offset.fromDirection(k * math.pi / 3 + i, 5.4),
            ], true),
            p..color = on(i.isEven ? 0xFFCBD4DC : 0xFFAAB6C2),
          )
          ..drawCircle(at, 2.4, p..color = on(0xFF7C8794));
      }
    case PartLook.box:
      canvas
        ..drawRect(const Rect.fromLTRB(-19, -13, 24, 20), p..color = shadow)
        ..drawRect(const Rect.fromLTRB(-22, -17, 22, 17), p..color = on(0xFFD2A06A))
        ..drawRect(const Rect.fromLTRB(-4, -17, 4, 17), p..color = on(0xFFEBC799));
  }
  canvas.restore();
}

/// Where each of [count] parts lies in a drawer of size [room], and how far it
/// is turned. The same drawer always looks the same. When [room] is full, the
/// rest lie on top of the others.
List<({Offset at, double turn})> layParts(PartLook look, int count, Size room, double scale) {
  final w = look.size.width * scale + 5, h = look.size.height * scale + 5;
  final across = math.max(1, (room.width / w).floor()),
      down = math.max(1, (room.height / h).floor());
  final cells = across * down;
  // The grid fills the room. Once every cell is taken, the next layer lies a
  // little to the side.
  return [
    for (var i = 0; i < count; i++)
      (
        at: Offset(
          room.width / across * ((i % cells) % across + .5) +
              math.sin(i * 12.9 + 1) * 3.4 +
              (i ~/ cells) * 5,
          room.height / down * ((i % cells) ~/ across + .5) +
              math.cos(i * 7.7) * 3 -
              (i ~/ cells) * 6,
        ),
        turn: math.sin(i * 5.1 + look.index) * (look == PartLook.tube ? .012 : .2),
      ),
  ];
}
