import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'lanyard.dart';

/// The two ribbons of the strap and the flat shadow the card throws on the
/// wall.
class StrapPainter extends CustomPainter {
  StrapPainter(
    this.body, {
    required this.card,
    required this.slot,
    required this.ribbon,
    required this.print,
    required this.shade,
    required this.flower,
    required this.showCard,
  }) : super(repaint: body);
  final Lanyard body;

  /// Size of the card on screen.
  final Size card;
  final double slot;
  final Color ribbon;
  final Color print;
  final Color shade;
  final BlossomSpec flower;

  /// False once the card is off its clip.
  final bool showCard;

  static const _wide = 19.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (showCard) _shadow(canvas);
    // The ribbons end in the ferrule, a little above the hook.
    final lean = clipLean(body, onCard: showCard);
    final up = Offset(math.sin(lean), -math.cos(lean)) * 34;
    const n = Lanyard.links;
    final pts = [for (final (i, p) in body.strap.indexed) p + up * (i * i / (n * n))];
    // The two ribbons spread towards the top, as if they went around a neck
    // above the screen.
    final back = [
      for (final (i, p) in pts.indexed) p + Offset(-34 * (1 - i / (pts.length - 1)), 0),
    ];
    final front = [
      for (final (i, p) in pts.indexed) p + Offset(34 * (1 - i / (pts.length - 1)), 0),
    ];
    canvas.save();
    canvas.translate(9, 15);
    _ribbon(canvas, back, shade, null);
    _ribbon(canvas, front, shade, null);
    canvas.restore();
    _ribbon(canvas, back, Color.lerp(ribbon, const Color(0xFF16102A), .26)!, null);
    _ribbon(canvas, front, ribbon, print);
  }

  void _shadow(Canvas canvas) {
    canvas
      ..save()
      ..translate(body.clip.dx + 15, body.clip.dy + 24)
      ..rotate(body.lean)
      ..scale(math.max(.05, math.cos(body.yaw).abs()), 1)
      ..drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          Offset(-card.width / 2, -slot) & card,
          Radius.circular(24 * card.width / 280),
        ),
        Paint()..color = shade,
      )
      ..restore();
  }

  void _ribbon(Canvas canvas, List<Offset> pts, Color color, Color? print) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    // Webbing gets narrower as it is pulled.
    final wide = _wide * (1 - .22 * body.strain);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = wide
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    if (print == null) return;
    final ink = Paint()..color = print;
    final mark = blossomOutline(flower, wide * .32);
    for (final m in path.computeMetrics()) {
      for (var d = m.length - 26; d > 0; d -= 27) {
        final t = m.getTangentForOffset(d)!;
        canvas
          ..save()
          ..translate(t.position.dx, t.position.dy)
          ..rotate(-t.angle)
          ..drawPath(mark, ink)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(StrapPainter old) =>
      old.showCard != showCard ||
      old.card != card ||
      old.ribbon != ribbon ||
      old.shade != shade ||
      old.flower != flower;
}

/// The tilt of the clip in radians, 0 when it hangs straight. It follows the
/// card, or the end of the strap once the card is off.
double clipLean(Lanyard body, {required bool onCard}) {
  if (onCard) return body.lean;
  final above = body.strap.elementAt(Lanyard.links - 1), end = body.clip;
  return math.atan2(above.dx - end.dx, end.dy - above.dy);
}

/// The metal clip. It is painted over the card, because its hook goes through
/// the slot.
class ClipPainter extends CustomPainter {
  ClipPainter(this.body, {required this.onCard}) : super(repaint: body);
  final Lanyard body;
  final bool onCard;

  @override
  void paint(Canvas canvas, Size size) {
    final steel = Paint()..color = const Color(0xFFC9CBD6);
    final dark = Paint()..color = const Color(0xFF8D90A3);
    canvas
      ..save()
      ..translate(body.clip.dx, body.clip.dy)
      ..rotate(clipLean(body, onCard: onCard))
      // Ferrule that holds both ribbons.
      ..drawRRect(
        RRect.fromRectAndRadius(const ui.Rect.fromLTWH(-13, -40, 26, 13), const Radius.circular(3)),
        steel,
      )
      ..drawRect(const ui.Rect.fromLTWH(-13, -31, 26, 4), dark)
      ..drawCircle(const Offset(0, -23.5), 5, dark)
      ..drawCircle(const Offset(0, -23.5), 2.2, steel)
      ..drawPath(
        Path()
          ..moveTo(0, -20)
          ..cubicTo(11, -17, 10, -2, 7, 3)
          ..arcToPoint(const Offset(-6, 1), radius: const Radius.circular(6.6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round
          ..color = steel.color,
      )
      ..drawLine(
        const Offset(-3.5, -18),
        const Offset(-6.4, -3),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = dark.color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(ClipPainter old) => old.onCard != onCard;
}
