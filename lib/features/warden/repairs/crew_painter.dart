import 'dart:math' as math;

import '../../../core/core.dart';

/// The back wall of the workshop: a pegboard of tools over a long bench.
class CrewPainter extends CustomPainter {
  const CrewPainter({
    required this.light,
    required this.clear,
    required this.floor,
    required this.crew,
  });
  final IndoorLight light;

  /// The line, from the top, above which nothing hangs. The headline stands
  /// there.
  final double clear;
  final double floor;
  final int crew;

  static const wall = Color(0xFF1C6562);
  static const _peg = Color(0xFFE9C58E);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, p = Paint();
    Paint fill(Color c) => p..color = light.on(c);
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(wall))
      ..drawRect(Rect.fromLTRB(0, floor - 10, w, size.height), fill(const Color(0xFFB98057)))
      ..drawRect(Rect.fromLTRB(0, floor - 10, w, floor - 5), fill(const Color(0xFF8A5638)));
    // The board runs off the right edge.
    final board = Rect.fromLTRB(w * .06, clear + 8, w + 8, floor - 62);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(board.shift(const Offset(0, 4)), const Radius.circular(6)),
        p..color = const Color(0x3314091F),
      )
      ..drawRRect(RRect.fromRectAndRadius(board, const Radius.circular(6)), fill(_peg));
    p.color = light.on(const Color(0xFFCFA468));
    for (var y = board.top + 9; y < board.bottom - 4; y += 11) {
      for (var x = board.left + 9; x < w; x += 11) {
        canvas.drawCircle(Offset(x, y), 1.1, p);
      }
    }
    _tools(canvas, size, board, fill);
    _bench(canvas, size, fill);
  }

  void _tools(Canvas canvas, Size size, Rect board, Paint Function(Color) fill) {
    final top = board.top + 12, k = ((board.height - 18) / 74).clamp(.5, 1.25);
    void at(double x, void Function() draw) {
      canvas
        ..save()
        ..translate(size.width * x, top)
        ..scale(k);
      draw();
      canvas.restore();
    }

    // Hammer.
    at(.46, () {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(-3.5, 6, 3.5, 58, const Radius.circular(3)),
          fill(const Color(0xFF8A4B2C)),
        )
        ..drawRRect(
          RRect.fromLTRBR(-15, 0, 13, 13, const Radius.circular(3)),
          fill(const Color(0xFF4A5060)),
        )
        ..drawRect(const Rect.fromLTRB(-15, 0, -9, 13), fill(const Color(0xFF6B7386)));
    });
    // Spanner.
    at(.55, () {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(-3, 10, 3, 54, const Radius.circular(3)),
          fill(const Color(0xFFD63A22)),
        )
        ..drawCircle(const Offset(0, 8), 9, fill(const Color(0xFFD63A22)))
        ..drawCircle(const Offset(0, 56), 7, fill(const Color(0xFFD63A22)))
        ..drawRect(const Rect.fromLTRB(-3.6, -3, 3.6, 8), fill(_peg))
        ..drawCircle(const Offset(0, 56), 3, fill(_peg));
    });
    // Saw, half behind whoever stands there.
    at(.96, () {
      canvas
        ..drawPath(
          Path()
            ..moveTo(-34, 4)
            ..lineTo(16, 0)
            ..lineTo(16, 18)
            ..lineTo(-34, 12)
            ..close(),
          fill(const Color(0xFFB9C4D2)),
        )
        ..drawRRect(
          RRect.fromLTRBR(12, -5, 34, 22, const Radius.circular(6)),
          fill(const Color(0xFFE2A01E)),
        );
    });
    // A coil of cable.
    at(.12, () {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..color = light.on(const Color(0xFF2F4E9E));
      for (var i = 0; i < 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(i * 1.6, 22), width: 30.0 - i * 6, height: 40.0 - i * 6),
          line,
        );
      }
    });
  }

  void _bench(Canvas canvas, Size size, Paint Function(Color) fill) {
    final w = size.width, top = floor - 50;
    canvas
      ..drawRect(Rect.fromLTRB(-4, top, w + 4, top + 8), fill(const Color(0xFFD9925B)))
      ..drawRect(Rect.fromLTRB(-4, top + 8, w + 4, floor - 8), fill(const Color(0xFF8E4F34)))
      ..drawRect(Rect.fromLTRB(-4, top + 8, w + 4, top + 11), fill(const Color(0xFF6E3826)));
    for (var i = 0; i < 4; i++) {
      final r = Rect.fromLTWH(w * (.02 + i * .25), top + 17, w * .21, 19);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(3)),
          fill(const Color(0xFFA9633E)),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: r.center, width: 18, height: 3.4),
            const Radius.circular(2),
          ),
          fill(const Color(0xFFE9B949)),
        );
    }
    // Paint tins and a jar of brushes in the middle.
    final x = w * .5;
    for (final (dx, h, c) in const [
      (-19.0, 19.0, Color(0xFF3E9A5F)),
      (3.0, 15.0, Color(0xFFF2B21E)),
    ]) {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(x + dx - 9, top - h, x + dx + 9, top, const Radius.circular(2)),
          fill(const Color(0xFFDDE3EA)),
        )
        ..drawRect(Rect.fromLTRB(x + dx - 9, top - h + 4, x + dx + 9, top - 4), fill(c));
    }
  }

  @override
  bool shouldRepaint(CrewPainter old) =>
      old.light != light || old.clear != clear || old.floor != floor || old.crew != crew;
}

/// The job cards on somebody's nail. No more than four are drawn.
class NailPainter extends CustomPainter {
  const NailPainter(this.cards, this.paper);
  final int cards;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint(), n = math.min(cards, 4);
    for (var i = 0; i < n; i++) {
      canvas
        ..save()
        ..translate(size.width / 2, 5)
        ..rotate((i - (n - 1) / 2) * .13 + .03);
      const page = Rect.fromLTWH(-14, 0, 28, 35);
      canvas
        ..drawRect(page.shift(const Offset(1, 2)), p..color = const Color(0x4014091F))
        ..drawRect(page, p..color = Color.lerp(paper, const Color(0xFF6E4A22), .05 * (n - 1 - i))!)
        ..drawRect(const Rect.fromLTWH(-9, 9, 18, 2.4), p..color = const Color(0xFF8A6A34))
        ..drawRect(const Rect.fromLTWH(-9, 15, 13, 2), p)
        ..drawRect(const Rect.fromLTWH(-9, 20, 16, 2), p)
        ..restore();
    }
    canvas
      ..drawCircle(Offset(size.width / 2, 7), 3.4, p..color = const Color(0xFF3B3548))
      ..drawCircle(Offset(size.width / 2 - 1, 6), 1.1, p..color = const Color(0xFFB9C4D2));
  }

  @override
  bool shouldRepaint(NailPainter old) => old.cards != cards || old.paper != paper;
}
