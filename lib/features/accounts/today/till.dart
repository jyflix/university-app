import '../../../core/core.dart';

/// The top of the brass till: the sum in its window, and the slot the roll
/// comes out of. Whatever follows it on the page seems to be printed by it.
class TillTop extends StatelessWidget {
  const TillTop({super.key, required this.sum, required this.busy});
  final int sum;

  /// Whether it is printing. A red light blinks meanwhile.
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'The till shows ${Fmt.rupees(sum)}',
    child: ExcludeSemantics(
      child: SizedBox(
        height: 128,
        child: Stack(
          children: [
            Positioned.fill(
              child: LivePaint(
                (canvas, size, time) =>
                    _paintTill(canvas, size, time, busy: busy, dark: context.hues.dark),
                of: (busy, context.hues.dark),
              ),
            ),
            Positioned(
              left: 34,
              right: 34,
              top: 18,
              height: 50,
              child: Align(
                alignment: Alignment.centerRight,
                child: MediaQuery.withNoTextScaling(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: RollingNumber(
                      sum,
                      prefix: '₹',
                      fromZero: true,
                      style: T.figure.size(32).tint(const Color(0xFFFFD977)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void _paintTill(Canvas canvas, Size size, double time, {required bool busy, required bool dark}) {
  Color on(int c) => dark ? Color.lerp(Color(c), const Color(0xFF1E1030), .22)! : Color(c);
  final w = size.width, h = size.height;
  final p = Paint();
  RRect box(double l, double t, double r, double b, double corner) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(corner));
  canvas
    ..drawRRect(box(8, 6, w - 8, h - 22, 22), p..color = on(0xFFE9B949))
    ..drawRRect(box(0, h - 48, w, h - 6, 15), p..color = on(0xFFB27F22))
    ..drawRRect(box(0, h - 48, w, h - 16, 15), p..color = on(0xFFF2C75C))
    ..drawRRect(box(28, 16, w - 28, 70, 11), p..color = on(0xFF8F6218))
    ..drawRRect(box(33, 20, w - 33, 66, 8), p..color = const Color(0xFF23302B))
    // The slot, and a light that blinks while it works.
    ..drawRRect(box(14, h - 26, w - 14, h - 12, 7), p..color = const Color(0xFF2B1A12))
    ..drawCircle(
      Offset(24, h - 37),
      4.4,
      p..color = busy && time % .4 < .2 ? const Color(0xFFFF6A4D) : on(0xFF9A3322),
    );
  // Five dots stamped into the brass.
  for (var i = 0; i < 5; i++) {
    canvas.drawCircle(Offset(w - 58 + i * 8.0, h - 37), 2.2, p..color = on(0xFFB27F22));
  }
}
