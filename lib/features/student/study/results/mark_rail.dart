import '../../../../core/core.dart';

/// A rail of marks with a notch at every letter grade. The thumb carries the
/// letter it stands on.
class MarkRail extends StatelessWidget {
  const MarkRail({super.key, required this.marks, required this.letter, required this.name, required this.color, required this.onChanged});
  final int marks;
  final String letter;
  final String name;
  final Color color;
  final ValueChanged<int> onChanged;

  static const from = 30, to = 100;
  static const letters = {40: 'C', 50: 'B', 60: 'B+', 70: 'A', 80: 'A+', 90: 'O'};
  static const _thumb = 46.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final track = box.maxWidth - _thumb;
        void at(double x) {
          final next = (from + (x - _thumb / 2) / track * (to - from)).round().clamp(from, to);
          if (next == marks) return;
          // Only a new letter is worth feeling.
          if (letters.keys.any((k) => (marks < k) != (next < k))) Buzz.tap(context);
          onChanged(next);
        }

        return Semantics(
          slider: true,
          label: name,
          value: '$marks marks, $letter',
          increasedValue: '${(marks + 5).clamp(from, to)} marks',
          decreasedValue: '${(marks - 5).clamp(from, to)} marks',
          onIncrease: () => onChanged((marks + 5).clamp(from, to)),
          onDecrease: () => onChanged((marks - 5).clamp(from, to)),
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
              child: SizedBox(
                height: 48,
                child: Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _RailPainter(marks, color, context.hues.well, context.hues.inkFaint))),
                  Positioned(
                    left: (marks - from) / (to - from) * track,
                    top: 7,
                    child: Container(
                      width: _thumb,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(color: color, shape: Corners.soft(12), shadows: [BoxShadow(color: const Color(0xFF1C1030).withValues(alpha: .22), blurRadius: 6, offset: const Offset(0, 2))]),
                      child: Text(letter, textScaler: TextScaler.noScaling, style: T.figure.size(18).tint(Hues.on(color))),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      });
}

class _RailPainter extends CustomPainter {
  _RailPainter(this.marks, this.color, this.rest, this.notch);
  final int marks;
  final Color color;
  final Color rest;
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    const half = MarkRail._thumb / 2;
    final track = size.width - half * 2, y = size.height / 2;
    double x(num m) => half + (m - MarkRail.from) / (MarkRail.to - MarkRail.from) * track;
    canvas
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(half - 6, y - 5, size.width - half + 6, y + 5), const Radius.circular(5)), Paint()..color = rest)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(half - 6, y - 5, x(marks), y + 5), const Radius.circular(5)), Paint()..color = color.withValues(alpha: .45));
    for (final k in MarkRail.letters.keys) {
      canvas.drawCircle(Offset(x(k), y), 2, Paint()..color = notch);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.marks != marks || old.color != color || old.rest != rest;
}
