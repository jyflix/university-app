import 'dart:math' as math;

import '../../../../core/core.dart';

/// The time left until a deadline, as a pencil that writes a line: the longer
/// the line, the less time and the less pencil is left.
class PencilTimer extends StatefulWidget {
  const PencilTimer({super.key, required this.left, required this.tone});

  /// Share of the time that is left, 0 to 1.
  final double left;
  final Color tone;

  @override
  State<PencilTimer> createState() => _PencilTimerState();
}

class _PencilTimerState extends State<PencilTimer> with InView {
  bool _writes = false;

  @override
  void arrived() => setState(() => _writes = true);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: _writes ? widget.left : 1),
    duration: context.motion(const Duration(milliseconds: 1100)),
    curve: Moves.inOut,
    builder: (context, v, _) => CustomPaint(
      size: const Size(double.infinity, 22),
      painter: _PencilPainter(v, widget.tone, context.hues.inkFaint),
    ),
  );
}

class _PencilPainter extends CustomPainter {
  _PencilPainter(this.left, this.tone, this.lead);
  final double left;
  final Color tone;
  final Color lead;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width;
    final tip = (w - 46) * (1 - left);
    // What has been written so far.
    final line = Path()..moveTo(0, h * .62);
    for (var x = 0.0; x <= tip; x += 4) {
      line.lineTo(x, h * .62 + math.sin(x * .21) * 1.3 + math.sin(x * .07) * 1.1);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = lead,
    );
    final top = h * .5 - 7, bottom = h * .5 + 7;
    final wood = tip + 17;
    Paint fill(Color c) => Paint()..color = c;
    canvas
      ..drawPath(
        Path()..addPolygon([Offset(tip, h * .5), Offset(wood, top), Offset(wood, bottom)], true),
        fill(const Color(0xFFF0CF9B)),
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(tip, h * .5),
          Offset(tip + 6, h * .5 - 2.5),
          Offset(tip + 6, h * .5 + 2.5),
        ], true),
        fill(const Color(0xFF2B2438)),
      )
      ..drawRect(Rect.fromLTRB(wood, top, w - 15, bottom), fill(tone))
      ..drawRect(
        Rect.fromLTRB(wood, top, w - 15, top + 4.4),
        fill(Color.lerp(tone, Colors.white, .3)!),
      )
      ..drawRect(
        Rect.fromLTRB(wood, bottom - 4.4, w - 15, bottom),
        fill(Color.lerp(tone, const Color(0xFF1C1030), .22)!),
      )
      ..drawRect(Rect.fromLTRB(w - 15, top - .5, w - 9, bottom + .5), fill(const Color(0xFFC9C2D4)))
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(w - 9, top, w, bottom),
          topRight: const Radius.circular(4),
          bottomRight: const Radius.circular(4),
        ),
        fill(const Color(0xFFF08A8A)),
      );
  }

  @override
  bool shouldRepaint(_PencilPainter old) =>
      old.left != left || old.tone != tone || old.lead != lead;
}
