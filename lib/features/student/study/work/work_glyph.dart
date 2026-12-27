import 'dart:math' as math;

import '../../../../core/core.dart';

/// A piece of work as a small sheet of paper: blank lines while it is open, a
/// paper plane once it is on its way, a red ring when it came back marked.
class WorkGlyph extends StatelessWidget {
  const WorkGlyph({super.key, required this.state, required this.tone, this.score});
  final WorkState state;
  final Color tone;

  /// The marks, written on the sheet in red. Null writes nothing.
  final int? score;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(44, 50),
    painter: _GlyphPainter(state, tone, context.hues.dark),
    child: score == null
        ? null
        : SizedBox(
            width: 44,
            height: 50,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(
                  '$score',
                  textScaler: TextScaler.noScaling,
                  style: T.figure.size(16).tint(Hues.stampRed),
                ),
              ),
            ),
          ),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.state, this.tone, this.dark);
  final WorkState state;
  final Color tone;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (state == WorkState.submitted) return _plane(canvas, size);
    final sheet = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 1, 38, 48),
      const Radius.circular(3),
    );
    final paper = dark ? const Color(0xFFE6E1EC) : Colors.white;
    canvas
      ..drawRRect(
        sheet.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawRRect(sheet, Paint()..color = paper)
      ..drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(3, 1, 38, 10),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        Paint()..color = tone,
      );
    if (state == WorkState.marked) {
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Hues.stampRed;
      final ring = Path();
      for (var i = 0; i <= 26; i++) {
        final a = -1.9 + i / 26 * 2 * math.pi * 1.06;
        final p = Offset(22 + math.cos(a) * (13.5 + i * .05), 30 + math.sin(a) * (11.5 + i * .06));
        i == 0 ? ring.moveTo(p.dx, p.dy) : ring.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(ring, pen);
      return;
    }
    final line = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFC9C1D6);
    for (final (y, w) in const [(20.0, 25.0), (27.0, 21.0), (34.0, 25.0), (41.0, 12.0)]) {
      canvas.drawLine(Offset(9.5, y), Offset(9.5 + w, y), line);
    }
  }

  void _plane(Canvas canvas, Size size) {
    final light = dark ? const Color(0xFFE6E1EC) : Colors.white;
    final trail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = tone;
    for (final (x, y, w) in const [(1.0, 41.0, 8.0), (6.0, 47.0, 6.0)]) {
      canvas.drawLine(Offset(x, y), Offset(x + w, y - w * .75), trail);
    }
    const nose = Offset(43, 5),
        left = Offset(3, 22),
        keel = Offset(17, 29),
        tail = Offset(20, 42),
        right = Offset(33, 38);
    Path tri(Offset a, Offset b, Offset c) => Path()..addPolygon([a, b, c], true);
    canvas
      ..drawPath(
        tri(nose, left, right).shift(const Offset(0, 3)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(
        tri(nose, keel, tail),
        Paint()..color = Color.lerp(tone, const Color(0xFF1C1030), .25)!,
      )
      ..drawPath(tri(nose, left, keel), Paint()..color = light)
      ..drawPath(
        tri(nose, const Offset(22, 32), right),
        Paint()..color = Color.lerp(light, tone, .28)!,
      );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.state != state || old.tone != tone || old.dark != dark;
}
