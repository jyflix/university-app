import 'dart:math' as math;

import '../../../../core/core.dart';

/// A luggage tag on a string.
class LuggageTag extends StatelessWidget {
  const LuggageTag({super.key, required this.child, this.string = 14, this.paper = Paper.buff});
  final Widget child;

  /// Length of the string it hangs by.
  final double string;
  final Paper paper;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _TagPainter(paper.of(context), string),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, string + 17, 12, 9),
          child: DefaultTextStyle.merge(style: const TextStyle(color: Hues.slipInk), child: child),
        ),
      );
}

class _TagPainter extends CustomPainter {
  _TagPainter(this.color, this.string);
  final Color color;
  final double string;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, m = w / 2;
    final cut = math.min(18.0, w * .2);
    final tag = Path()
      ..moveTo(cut, string)
      ..lineTo(w - cut, string)
      ..lineTo(w, string + 12)
      ..lineTo(w, size.height - 3)
      ..quadraticBezierTo(w, size.height, w - 3, size.height)
      ..lineTo(3, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - 3)
      ..lineTo(0, string + 12)
      ..close();
    final hole = Offset(m, string + 8);
    canvas
      ..drawPath(tag.shift(const Offset(0, 3)), Paint()..color = const Color(0x33160E22))
      ..drawPath(tag, Paint()..color = color)
      ..drawCircle(hole, 5, Paint()..color = const Color(0xFFB9573A))
      ..drawCircle(hole, 2.4, Paint()..color = const Color(0xFF3A2430))
      ..drawPath(
          Path()
            ..moveTo(m - 5, 0)
            ..quadraticBezierTo(m - 2, string * .6, hole.dx, hole.dy)
            ..quadraticBezierTo(m + 3, string * .5, m + 5, 0),
          Paint()
            ..color = const Color(0xFFF3E2C0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_TagPainter old) => old.color != color || old.string != string;
}
