import '../../../../core/core.dart';

/// A slider for the marks in one course, with a notch at every letter grade. The
/// thumb shows the letter for its marks. It follows a finger and slides to where
/// the rail is tapped.
class MarkRail extends StatefulWidget {
  const MarkRail({
    super.key,
    required this.marks,
    required this.letter,
    required this.name,
    required this.color,
    required this.onChanged,
  });
  final int marks;
  final String letter;
  final String name;
  final Color color;
  final ValueChanged<int> onChanged;

  /// The lowest and the highest marks that can be chosen.
  static const from = 30, to = 100;

  /// The letter grades by the marks at which they begin.
  static const letters = {40: 'C', 50: 'B', 60: 'B+', 70: 'A', 80: 'A+', 90: 'O'};
  static const _thumb = 46.0;

  @override
  State<MarkRail> createState() => _MarkRailState();
}

class _MarkRailState extends State<MarkRail> {
  bool _held = false;

  void _at(double x, double track) {
    final next = (MarkRail.from + (x - MarkRail._thumb / 2) / track * (MarkRail.to - MarkRail.from))
        .round()
        .clamp(MarkRail.from, MarkRail.to);
    if (next == widget.marks) return;
    // The phone only vibrates when the letter changes.
    if (MarkRail.letters.keys.any((k) => (widget.marks < k) != (next < k))) Buzz.tap(context);
    widget.onChanged(next);
  }

  int _by(int step) => (widget.marks + step).clamp(MarkRail.from, MarkRail.to);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final track = box.maxWidth - MarkRail._thumb;
      return Semantics(
        slider: true,
        label: widget.name,
        value: '${widget.marks} marks, ${widget.letter}',
        increasedValue: '${_by(5)} marks',
        decreasedValue: '${_by(-5)} marks',
        onIncrease: () => widget.onChanged(_by(5)),
        onDecrease: () => widget.onChanged(_by(-5)),
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _at(d.localPosition.dx, track),
            onHorizontalDragStart: (_) => setState(() => _held = true),
            onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, track),
            onHorizontalDragEnd: (_) => setState(() => _held = false),
            onHorizontalDragCancel: () => _held ? setState(() => _held = false) : null,
            child: SizedBox(
              height: 48,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: widget.marks.toDouble()),
                duration: _held ? Duration.zero : context.motion(Moves.brisk),
                curve: Moves.spring,
                child: Container(
                  width: MarkRail._thumb,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: widget.color,
                    shape: Corners.soft(12),
                    shadows: [
                      BoxShadow(
                        color: const Color(0xFF1C1030).withValues(alpha: .22),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    widget.letter,
                    textScaler: TextScaler.noScaling,
                    style: T.label.size(17).weight(720).tint(Hues.on(widget.color)),
                  ),
                ),
                builder: (context, marks, thumb) => Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RailPainter(
                          marks,
                          widget.color,
                          context.hues.well,
                          context.hues.inkFaint,
                        ),
                      ),
                    ),
                    Positioned(
                      left: (marks - MarkRail.from) / (MarkRail.to - MarkRail.from) * track,
                      top: 7,
                      child: thumb!,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _RailPainter extends CustomPainter {
  _RailPainter(this.marks, this.color, this.rest, this.notch);
  final double marks;
  final Color color;
  final Color rest;
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    const half = MarkRail._thumb / 2;
    final track = size.width - half * 2, y = size.height / 2;
    double x(num m) => half + (m - MarkRail.from) / (MarkRail.to - MarkRail.from) * track;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(half - 6, y - 5, size.width - half + 6, y + 5),
          const Radius.circular(5),
        ),
        Paint()..color = rest,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(half - 6, y - 5, x(marks), y + 5),
          const Radius.circular(5),
        ),
        Paint()..color = color.withValues(alpha: .45),
      );
    for (final k in MarkRail.letters.keys) {
      canvas.drawCircle(Offset(x(k), y), 2, Paint()..color = notch);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.marks != marks || old.color != color || old.rest != rest;
}
