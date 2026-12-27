import 'dart:math' as math;

import '../../../../core/core.dart';
import '../point_at.dart';

/// Where it hurts, and what to call it on the slip.
enum Ache {
  head('Headache', 'My head', Offset(41, 9), left: true),
  throat('Sore throat', 'My throat', Offset(53, 47)),
  chest('Cough and cold', 'My chest', Offset(62, 66)),
  belly('Stomach ache', 'My stomach', Offset(47, 86), left: true),
  hand('Sore wrist', 'My hand', Offset(17, 101), left: true),
  leg('Twisted ankle', 'My foot', Offset(62, 170)),
  all('Fever', 'I feel hot', Offset(92, 149));

  const Ache(this.reason, this.short, this.at, {this.left = false});
  final String reason;
  final String short;

  /// Where it is in the drawing, which is 100 units wide and 178 tall.
  final Offset at;

  /// Whether its name stands to the left of the drawing, not to the right.
  final bool left;
}

/// A drawing of you in a clinic gown, to point at what hurts.
class BodyMap extends StatelessWidget {
  const BodyMap({super.key, required this.face, required this.ache, required this.onPick});
  final Face face;
  final Ache? ache;
  final ValueChanged<Ache> onPick;

  /// What the drawing covers, from the hand on the left to the thermometer.
  static const _solid = Rect.fromLTRB(12, 0, 99, 178);

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    return SizedBox(
      height: math.min(330, MediaQuery.sizeOf(context).height * .39),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: Corners.soft()),
        child: PointAt<Ache>(
          parts: [for (final a in Ache.values) (value: a, name: a.short, at: a.at, left: a.left)],
          picked: ache,
          onPick: onPick,
          place: (size, left, right) => Placement.fit(
            size,
            _solid,
            left: left,
            right: right,
            foot: size.height - 8,
            tallest: size.height - 20,
          ),
          picture: (at) => LivePaint(of: (face, light, ache, at), (canvas, size, time) {
            final p = Paint();
            canvas
              ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFCDEBD9)))
              ..drawRect(
                Rect.fromLTRB(0, size.height * .82, size.width, size.height),
                p..color = light.wall(const Color(0xFFEFE0C8)),
              )
              ..save();
            at.apply(canvas);
            _paintFigure(canvas);
            canvas.restore();
          }),
        ),
      ),
    );
  }

  void _paintFigure(Canvas canvas) {
    final bare = Paint()
      ..color = skinOf(face)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8.5;
    const gown = Color(0xFFF7FBF4), fold = Color(0xFFD9E8DC);
    canvas
      ..drawOval(const Rect.fromLTRB(22, 170, 84, 178), Paint()..color = const Color(0x22241C30))
      // Legs and feet.
      ..drawLine(const Offset(41, 126), const Offset(40, 168), bare)
      ..drawLine(const Offset(59, 126), const Offset(60, 168), bare)
      ..drawLine(const Offset(39, 171), const Offset(35, 172.5), bare)
      ..drawLine(const Offset(61, 171), const Offset(65, 172.5), bare)
      // Arms.
      ..drawLine(const Offset(29, 66), const Offset(17, 101), bare)
      ..drawLine(const Offset(71, 66), const Offset(83, 101), bare);

    // Head from the portrait, without its clothes.
    canvas
      ..save()
      ..translate(17, -10)
      ..scale(.66)
      ..clipRect(const Rect.fromLTRB(0, 0, 100, 78));
    paintFace(canvas, face);
    canvas.restore();

    canvas
      ..drawPath(
        Path()
          ..moveTo(41, 47)
          ..quadraticBezierTo(50, 56, 59, 47)
          ..quadraticBezierTo(74, 50, 77, 62)
          ..lineTo(82, 80)
          ..lineTo(72, 83)
          ..lineTo(76, 132)
          ..lineTo(24, 132)
          ..lineTo(28, 83)
          ..lineTo(18, 80)
          ..lineTo(23, 62)
          ..quadraticBezierTo(26, 50, 41, 47)
          ..close(),
        Paint()..color = gown,
      )
      ..drawPath(
        Path()
          ..moveTo(59, 47)
          ..quadraticBezierTo(74, 50, 77, 62)
          ..lineTo(82, 80)
          ..lineTo(72, 83)
          ..lineTo(76, 132)
          ..lineTo(60, 132)
          ..lineTo(62, 80)
          ..close(),
        Paint()..color = fold,
      );
    final dot = Paint()..color = const Color(0xFF6DBB92);
    for (final o in const [
      Offset(34, 66),
      Offset(44, 74),
      Offset(54, 66),
      Offset(36, 88),
      Offset(47, 98),
      Offset(57, 88),
      Offset(33, 110),
      Offset(44, 120),
      Offset(56, 112),
      Offset(68, 72),
      Offset(68, 98),
      Offset(70, 122),
    ]) {
      canvas.drawCircle(o, 1.3, dot);
    }

    // A thermometer for when it is everything at once.
    final hot = ache == Ache.all;
    canvas
      ..drawLine(
        const Offset(92, 116),
        const Offset(92, 146),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(92, 149), 6, Paint()..color = Colors.white)
      ..drawCircle(const Offset(92, 149), 3.8, Paint()..color = const Color(0xFFD9482B))
      ..drawLine(
        Offset(92, hot ? 118 : 134),
        const Offset(92, 147),
        Paint()
          ..color = const Color(0xFFD9482B)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
  }
}
