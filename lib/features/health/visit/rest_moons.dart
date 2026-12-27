import 'dart:math' as math;

import '../../../core/core.dart';

/// Asks for the days of rest, with one small moon for each. Touch a moon or run a
/// finger along them. A touch on the last one that is lit takes it away.
class RestMoons extends StatelessWidget {
  const RestMoons({
    super.key,
    required this.days,
    required this.onChanged,
    this.back = 'Back to class',
  });

  /// The days chosen, 0 to [most]. Null while nothing has been chosen.
  final int? days;
  final ValueChanged<int> onChanged;

  /// The words for the end of the rest: `Back to class`, `Back at work`.
  final String back;

  static const most = 7;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.campus.clock.now;
    final n = days ?? 0;
    void set(int to) {
      if (to == days) return;
      Buzz.tick(context);
      onChanged(to);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final one = box.maxWidth / most;
            int at(double x) => (x / one).ceil().clamp(1, most);
            return Semantics(
              slider: true,
              label: 'Days of rest',
              value: '$n',
              increasedValue: '${math.min(most, n + 1)}',
              decreasedValue: '${math.max(0, n - 1)}',
              onIncrease: () => set(math.min(most, n + 1)),
              onDecrease: () => set(math.max(0, n - 1)),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => set(at(d.localPosition.dx) == n ? n - 1 : at(d.localPosition.dx)),
                onHorizontalDragUpdate: (d) => set(at(d.localPosition.dx)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2452),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SizedBox(
                    height: 74,
                    child: Row(
                      children: [
                        for (var i = 0; i < most; i++)
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: i < n ? 1 : 0),
                              duration: context.motion(Duration(milliseconds: 300 + 40 * i)),
                              curve: Curves.easeOutBack,
                              builder: (_, t, _) =>
                                  CustomPaint(size: Size.infinite, painter: _MoonPainter(t, i)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                n == 0
                    ? (days == null ? 'Touch a moon for each day.' : '$back today.')
                    : '$back ${Fmt.dayIn(dayPlus(now, n), now)}.',
                style: T.body.tint(h.inkSoft),
              ),
            ),
            const SizedBox(width: 10),
            ChoicePill('No rest', on: days == 0, onTap: () => set(0)),
          ],
        ),
      ],
    );
  }
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.lit, this.index);
  final double lit;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = math.min(size.width * .36, 17.0) * (.84 + .16 * lit);
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(center: c + Offset(r * .62, -r * .3), radius: r * .84));
    final moon = Path.combine(PathOperation.difference, disc, bite);
    final p = Paint();
    if (lit > 0) {
      canvas.drawCircle(
        c,
        r * 1.5,
        p..color = const Color(0xFFFFD35C).withValues(alpha: .13 * lit.clamp(0, 1)),
      );
    }
    canvas
      ..drawPath(
        moon,
        p..color = Color.lerp(const Color(0xFF514785), const Color(0xFFFFDE7A), lit.clamp(0, 1))!,
      )
      ..drawCircle(
        c + Offset(r * .74, -r * .62 + index % 3 * 3),
        1.6 * lit.clamp(0, 1),
        p..color = const Color(0xFFFFF4E2),
      );
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.lit != lit || old.index != index;
}
