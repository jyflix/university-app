import 'dart:math' as math;

import '../../../../core/core.dart';

/// Somebody holding up a slip for you to read. It stays in their hands. Tap
/// them and they hide behind it for a moment.
class HeldSlip extends StatefulWidget {
  const HeldSlip({
    super.key,
    required this.face,
    required this.name,
    required this.wall,
    required this.child,
  });

  /// The face of whoever holds the slip. Null when nobody does, and only the
  /// wall is there.
  final Face? face;
  final String name;

  /// Colour of the wall behind them.
  final Color wall;
  final Widget child;

  @override
  State<HeldSlip> createState() => _HeldSlipState();
}

class _HeldSlipState extends State<HeldSlip> with SingleTickerProviderStateMixin {
  late final AnimationController _duck = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  /// Smaller on a short screen, so that more of the slip is in sight.
  double get _bust => MediaQuery.sizeOf(context).height < 700 ? 108 : 148;
  double get _shown => _bust * .825;

  @override
  void dispose() {
    _duck.dispose();
    super.dispose();
  }

  void _hide() {
    Buzz.tap(context);
    if (!context.calm) _duck.forward(from: 0);
  }

  /// Down fast, a wait, and up again a little too far.
  double get _down => switch (_duck.value) {
    0 => 0,
    final t when t < .16 => Curves.easeIn.transform(t / .16),
    final t when t < .6 => 1,
    final t => 1 - Curves.easeOutBack.transform((t - .6) / .4),
  };

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final face = widget.face;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: _shown + 92,
          child: DecoratedBox(
            decoration: ShapeDecoration(color: light.wall(widget.wall), shape: Corners.soft()),
          ),
        ),
        if (face != null)
          Positioned(
            left: 0,
            right: 0,
            top: 14,
            height: _shown,
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                child: Semantics(
                  image: true,
                  label: widget.name,
                  child: GestureDetector(
                    onTap: _hide,
                    child: AnimatedBuilder(
                      animation: _duck,
                      builder: (context, _) => LivePaint(
                        of: (face, _duck.value),
                        size: Size(_bust, _shown),
                        (canvas, size, time) {
                          final blink = (time % 4.3) < .14 ? 1.0 : 0.0;
                          canvas
                            ..translate(0, _down * _shown * .72 + math.sin(time * 1.1) * 1.2)
                            ..scale(_bust / 100);
                          paintFace(canvas, face, lids: blink);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(14, 14 + (face == null ? 60 : _shown), 14, 0),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              if (face != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: -13,
                  height: 30,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: CustomPaint(painter: _FingersPainter(skinOf(face))),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Four fingers of each hand, folded over the edge of the paper.
class _FingersPainter extends CustomPainter {
  _FingersPainter(this.skin);
  final Color skin;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Color.lerp(skin, const Color(0xFF3A1420), .22)!;
    final c = size.width / 2;
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < 4; i++) {
        final x = c + side * (78 + i * 10.5);
        final long = const [21.0, 24.0, 23.0, 18.0][i];
        final finger = RRect.fromLTRBR(x - 4.8, 0, x + 4.8, long, const Radius.circular(4.8));
        canvas
          ..drawRRect(finger.shift(const Offset(0, 1.6)), Paint()..color = const Color(0x2A120C20))
          ..drawRRect(finger, Paint()..color = skin)
          ..drawLine(
            Offset(x - 2, 9),
            Offset(x + 2, 9),
            Paint()
              ..color = dark
              ..strokeWidth = 1.1
              ..strokeCap = StrokeCap.round,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_FingersPainter old) => old.skin != skin;
}
