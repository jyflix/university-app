import 'dart:math' as math;

import '../core.dart';

/// The canteen's sign on its cord. One side says that people may order by phone,
/// the other when they may do so again. The kitchen turns it, and everybody who
/// looks at the menu sees the same sign.
class ShopSign extends StatefulWidget {
  const ShopSign({
    super.key,
    required this.open,
    required this.back,
    this.onTurn,
    this.small = false,
  });
  final bool open;

  /// What the closed side says: `Back at 10:35 am`.
  final String back;

  /// Called when the sign is touched. Null where it can only be read.
  final VoidCallback? onTurn;

  /// A smaller sign to stand beside text. It leaves out the second line.
  final bool small;

  @override
  State<ShopSign> createState() => _ShopSignState();
}

class _ShopSignState extends State<ShopSign> {
  /// What the closed side said last. It keeps saying so while it turns away.
  late String _back = widget.back;

  @override
  Widget build(BuildContext context) {
    final ShopSign(:open, :onTurn) = widget;
    if (!open) _back = widget.back;
    final sign = TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 0 : 1),
      duration: context.motion(const Duration(milliseconds: 1100)),
      curve: Curves.linear,
      builder: (context, t, _) {
        // Half a turn, then it swings out on its nail.
        final turn = Curves.easeInOutCubic.transform((t / .5).clamp(0, 1));
        final swing = t <= 0 || t >= 1 ? 0.0 : math.sin(t * math.pi * 5) * .05 * (1 - t);
        final front = turn < .5;
        return Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0012)
            ..rotateZ(swing)
            ..rotateY(math.pi * (front ? turn : turn - 1)),
          child: _Side(open: front, back: _back, small: widget.small),
        );
      },
    );
    return Semantics(
      button: onTurn != null,
      label: open ? 'The sign says: Open, phones may order' : 'The sign says: $_back',
      hint: onTurn == null
          ? null
          : (open ? 'Turns it, and phones have to wait' : 'Turns it, and phones may order'),
      onTap: onTurn,
      child: ExcludeSemantics(
        child: onTurn == null ? sign : Press(onTap: onTurn, give: .985, child: sign),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.open, required this.back, required this.small});
  final bool open;
  final String back;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final ink = open ? const Color(0xFF1F5B3A) : const Color(0xFFFFF4E2);
    return SizedBox(
      height: small ? 72 : 98,
      width: double.infinity,
      child: CustomPaint(
        painter: _SignPainter(light, open: open, small: small),
        child: Padding(
          padding: small
              ? const EdgeInsets.fromLTRB(13, 24, 13, 5)
              : const EdgeInsets.fromLTRB(26, 32, 26, 6),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    open ? 'Open' : back,
                    style: T
                        .style(small ? 21 : 25, 760, width: 106, height: 1.05)
                        .tint(light.on(ink)),
                  ),
                ),
                if (!small)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      open ? 'Phones may order' : 'The kitchen is catching up',
                      style: T.small.weight(560).tint(light.on(ink)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SignPainter extends CustomPainter {
  _SignPainter(this.light, {required this.open, required this.small});
  final IndoorLight light;
  final bool open;
  final bool small;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, x = w / 2, p = Paint();
    final top = small ? 20.0 : 28.0, hole = small ? 19.0 : 34.0;
    final board = RRect.fromLTRBR(
      math.max(0, x - 165),
      top,
      math.min(w, x + 165),
      size.height - 3,
      Radius.circular(small ? 10 : 12),
    );
    final cord = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = light.on(const Color(0xFF9A7A5C));
    canvas
      ..drawPath(
        Path()
          ..moveTo(board.left + hole, top + 7)
          ..lineTo(x, 5)
          ..lineTo(board.right - hole, top + 7),
        cord,
      )
      ..drawRRect(board.shift(const Offset(0, 3)), p..color = const Color(0x33241030))
      ..drawRRect(
        board,
        p..color = light.on(open ? const Color(0xFFFFF4E2) : const Color(0xFFB3401F)),
      )
      ..drawRRect(
        board.deflate(small ? 4 : 5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = light.on(open ? const Color(0xFF2F8A57) : const Color(0xFFF2B083)),
      );
    for (final x in [board.left + hole, board.right - hole]) {
      canvas.drawCircle(
        Offset(x, top + 9),
        small ? 2.4 : 3.2,
        p..color = light.on(const Color(0xFF6B4A3E)),
      );
    }
    canvas
      ..drawCircle(Offset(x, 5), 4.4, p..color = light.on(const Color(0xFF6B4A3E)))
      ..drawCircle(Offset(x - 1, 4), 1.5, p..color = light.on(const Color(0xFFD9B48F)));
  }

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.light != light || old.open != open || old.small != small;
}
