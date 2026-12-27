import 'dart:math' as math;

import '../../../../core/core.dart';

/// Somebody on the bench. When their place changes they walk there.
class WaitingPerson extends StatefulWidget {
  const WaitingPerson({
    super.key,
    required this.person,
    required this.token,
    required this.at,
    required this.width,
    required this.gone,
    required this.me,
  });
  final Person person;
  final int token;

  /// Middle of the seat.
  final Offset at;
  final double width;

  /// Whether they have gone through the door, in to the doctor.
  final bool gone;
  final bool me;

  @override
  State<WaitingPerson> createState() => _WaitingPersonState();
}

class _WaitingPersonState extends State<WaitingPerson> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this, value: 1);
  late Offset _from = widget.at;

  @override
  void didUpdateWidget(WaitingPerson old) {
    super.didUpdateWidget(old);
    if (old.at == widget.at) return;
    // Only a change of seat is a walk. The same seat on a changed scene is not.
    if (old.width != widget.width || (old.at.dx == widget.at.dx) || context.calm) {
      _from = widget.at;
      _walk.value = 1;
      return;
    }
    _from = _now(old.at);
    final steps = (widget.at - _from).distance / 52;
    _walk
      ..duration = Duration(milliseconds: 420 + (steps * 210).round())
      ..forward(from: 0);
  }

  Offset _now(Offset to) => Offset.lerp(_from, to, Curves.easeInOut.transform(_walk.value))!;

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    return AnimatedBuilder(
      animation: _walk,
      builder: (context, child) {
        final t = _walk.value;
        final at = _now(widget.at);
        final hop = t >= 1 ? 0.0 : math.sin(at.dx / 13).abs() * 7 * math.sin(math.pi * t);
        final fade = widget.gone ? 1 - Curves.easeIn.transform(((t - .55) / .45).clamp(0, 1)) : 1.0;
        return Positioned(
          left: at.dx - w / 2,
          top: at.dy - w - hop,
          child: Opacity(
            opacity: fade,
            child: Transform.rotate(angle: t >= 1 ? 0 : math.sin(at.dx / 13) * .06, child: child),
          ),
        );
      },
      child: Semantics(
        label: widget.me ? 'You, token ${widget.token}' : 'Someone with token ${widget.token}',
        child: ExcludeSemantics(
          child: SizedBox(
            width: w,
            height: w + 26,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                CustomPaint(size: Size(w, w + 26), painter: _LegsPainter()),
                CustomPaint(
                  size: Size.square(w),
                  painter: BustPainter(widget.person.face, widget.token, mine: widget.me),
                ),
                if (widget.me)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -13,
                    child: Center(
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: context.hues.bloom,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          child: MediaQuery.withNoTextScaling(
                            child: Text(
                              'You',
                              style: T.tiny.weight(700).tint(context.hues.onBloom),
                            ),
                          ),
                        ),
                      ),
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

/// Head, shoulders, and both hands around a mint token.
class BustPainter extends CustomPainter {
  BustPainter(this.face, this.token, {this.mine = false});
  final Face face;
  final int token;
  final bool mine;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100)
      ..save()
      ..clipRect(const Rect.fromLTRB(-10, -30, 110, 101));
    paintFace(canvas, face, fine: size.width > 60);
    canvas.restore();
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTRB(33, 80, 67, 108),
      const Radius.circular(3),
    );
    canvas
      ..drawRRect(card.shift(const Offset(0, 1.6)), Paint()..color = const Color(0x33241C30))
      ..drawRRect(card, Paint()..color = mine ? const Color(0xFFFFE079) : Paper.mint.day);
    final number = TextPainter(
      text: TextSpan(text: '$token', style: T.figure.size(22).tint(Hues.slipInk)),
      textDirection: TextDirection.ltr,
    )..layout();
    number
      ..paint(canvas, Offset(50 - number.width / 2, 94 - number.height / 2))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(BustPainter old) => old.face != face || old.token != token || old.mine != mine;
}

/// Knees, shins and shoes under the bench.
class _LegsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cloth = Paint()..color = const Color(0xFF3B3350);
    final shoe = Paint()..color = const Color(0xFF241C30);
    canvas.drawRRect(
      RRect.fromLTRBR(w * .16, w * .93, w * .84, w + 10, const Radius.circular(9)),
      cloth,
    );
    for (final x in [w * .22, w * .56]) {
      canvas
        ..drawRRect(
          RRect.fromLTRBR(x, w, x + w * .22, size.height - 3, const Radius.circular(4)),
          cloth,
        )
        ..drawRRect(
          RRect.fromLTRBR(
            x - 2,
            size.height - 6,
            x + w * .22 + 2,
            size.height + 1,
            const Radius.circular(3),
          ),
          shoe,
        );
    }
  }

  @override
  bool shouldRepaint(_LegsPainter old) => false;
}
