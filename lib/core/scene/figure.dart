import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../campus/people.dart';
import '../face/face_avatar.dart';
import '../motion/ambient.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import 'sky.dart';

/// Somebody with their own face, from hair to shoes, [height] tall and with
/// their shoes at [at]. The head is large, as on every drawing here, so people
/// can be told apart when they are small.
///
/// [step] counts steps: legs and arms swing with it, a whole number stands
/// still. A person who is [sitting] has the middle of the seat at [at], and
/// [step] swings the shins. [raise] lifts the arm on the right from hanging
/// down (0) to straight up (1). [held] paints something in that hand; the
/// canvas is moved there and one unit is a hundredth of a head and shoulders.
void paintFigure(
  Canvas canvas,
  Offset at,
  double height,
  Face face, {
  SkyTone? tone,
  double step = 0,
  bool sitting = false,
  double raise = 0,
  double lids = 0,
  Color? bag,
  void Function(Canvas canvas)? held,
}) {
  final unit = height / _tall;
  final swing = math.sin(step * math.pi);
  final hop = sitting ? 0.0 : swing.abs() * 2.6;
  final shade = tone?.shade(.6);
  final dim = shade != null && shade.a > .02;
  if (dim) {
    final box = Rect.fromLTRB(
      at.dx - height * .5,
      at.dy - height * 1.1,
      at.dx + height * .5,
      at.dy + height * .34,
    );
    canvas.saveLayer(box, Paint()..colorFilter = ColorFilter.mode(shade, BlendMode.srcATop));
  }
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(unit)
    ..translate(-50, -(sitting ? _seat : _feet) - hop);
  final wear = wearOf(face);
  final dark = Color.lerp(wear, const Color(0xFF1C1726), .2)!;
  final skin = skinOf(face);
  final cloth = _trousers[(face.wear + face.skin) % _trousers.length];
  final kurta = (face.wear + face.hair.index).isEven;
  final limb = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final fill = Paint();

  void leg(double hip, double lean, double lift, Color color) {
    final foot = Offset(hip + lean * 15, _feet - 4 - lift);
    canvas
      ..drawLine(
        Offset(hip, 112),
        foot,
        limb
          ..strokeWidth = 13
          ..color = color,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          foot.dx - 8.5,
          foot.dy - 1.5,
          foot.dx + 8.5,
          foot.dy + 5,
          const Radius.circular(4),
        ),
        fill..color = _shoe,
      );
  }

  final behind = Color.lerp(cloth, const Color(0xFF1C1726), .22)!;
  if (sitting) {
    for (final (x, s) in [(41.0, swing), (59.0, -swing)]) {
      final foot = Offset(x + s * 4, 151 - s.abs() * 3);
      canvas
        ..drawLine(
          Offset(x, 118),
          foot,
          limb
            ..strokeWidth = 12.5
            ..color = behind,
        )
        ..drawRRect(
          RRect.fromLTRBR(
            foot.dx - 8.5,
            foot.dy - 1,
            foot.dx + 8.5,
            foot.dy + 5.5,
            const Radius.circular(4),
          ),
          fill..color = _shoe,
        );
    }
  } else {
    leg(57, -swing, swing > 0 ? 0 : -swing * 5, behind);
    leg(43, swing, swing > 0 ? swing * 5 : 0, cloth);
  }

  // The arm on the left hangs behind the body, the other one in front.
  final far = Offset(27 - swing * 9, sitting ? 110 : 114);
  canvas
    ..drawLine(
      const Offset(33, 86),
      far,
      limb
        ..strokeWidth = 10.5
        ..color = dark,
    )
    ..drawCircle(far + const Offset(0, 3), 5, fill..color = skin);

  paintFace(
    canvas,
    face,
    lids: lids,
    fine: height > 74,
    body: (canvas) {
      final hem = sitting ? 119.0 : (kurta ? 131.0 : 116.0), wide = sitting || !kurta ? 21.5 : 25.0;
      final torso = Path()
        ..moveTo(42, 75)
        ..cubicTo(33, 77, 27.5, 79, 27, 88)
        ..lineTo(50 - wide, hem - 4)
        ..quadraticBezierTo(50 - wide, hem, 54 - wide, hem)
        ..lineTo(46 + wide, hem)
        ..quadraticBezierTo(50 + wide, hem, 50 + wide, hem - 4)
        ..lineTo(73, 88)
        ..cubicTo(72.5, 79, 67, 77, 58, 75)
        ..close();
      canvas
        ..drawPath(torso, fill..color = wear)
        ..save()
        ..clipPath(torso)
        ..drawRect(const Rect.fromLTRB(50, 70, 80, 134), fill..color = dark)
        ..restore();
      if (sitting) {
        canvas.drawRRect(
          RRect.fromLTRBR(32, 109, 68, 124, const Radius.circular(7)),
          fill..color = cloth,
        );
      }
      if (bag != null) {
        canvas
          ..drawLine(
            const Offset(37, 78),
            const Offset(69, 112),
            limb
              ..strokeWidth = 3.4
              ..color = Color.lerp(bag, const Color(0xFF1C1726), .3)!,
          )
          ..drawRRect(
            RRect.fromLTRBR(58, 106, 80, 128, const Radius.circular(5)),
            fill..color = bag,
          );
      }
    },
  );

  final a = .12 + raise * 2.6 - (raise > 0 ? 0 : swing * .3);
  const shoulder = Offset(67, 86);
  final hand = shoulder + Offset(math.sin(a), math.cos(a)) * 31;
  canvas
    ..drawLine(
      shoulder,
      hand,
      limb
        ..strokeWidth = 10.5
        ..color = Color.lerp(wear, const Color(0xFF1C1726), .1)!,
    )
    ..save()
    ..translate(hand.dx, hand.dy);
  held?.call(canvas);
  canvas
    ..drawCircle(Offset(math.sin(a), math.cos(a)) * 3, 5, fill..color = skin)
    ..restore()
    ..restore();
  if (dim) canvas.restore();
}

/// From the top of the hair to the ground, in the units of [paintFace].
const _tall = 146.0, _feet = 160.0, _seat = 121.0;
const _shoe = Color(0xFF241C30);
const _trousers = [Color(0xFF3B3350), Color(0xFF3F4F78), Color(0xFF6B5546), Color(0xFF2F4A4C)];

/// A person in a scene. Put it in the scene's `Stack`: it finds its own place.
/// When [at] changes they walk there, at the pace of somebody that tall.
class SceneFigure extends StatefulWidget {
  const SceneFigure(
    this.face, {
    super.key,
    required this.at,
    required this.height,
    this.seed = 0,
    this.tone,
    this.sitting = false,
    this.asleep = false,
    this.raise = 0,
    this.bag,
    this.held,
    this.leaves = false,
    this.onTap,
    this.label,
    this.onArrive,
  });

  final Face face;

  /// Where the shoes are, or the middle of the seat.
  final Offset at;
  final double height;

  /// Decides when they blink and shift their weight.
  final int seed;
  final SkyTone? tone;
  final bool sitting;
  final bool asleep;

  /// How far the arm on the right is up, 0 to 1. Changes glide.
  final double raise;
  final Color? bag;

  /// What is in the raised hand. See [paintFigure].
  final void Function(Canvas canvas)? held;

  /// Whether they fade out at the end of the walk, as if they went through a door
  /// or round a corner.
  final bool leaves;

  final VoidCallback? onTap;

  /// Who it is and what they are waiting for, for screen readers.
  final String? label;

  /// Called at the end of every walk.
  final VoidCallback? onArrive;

  @override
  State<SceneFigure> createState() => _SceneFigureState();
}

class _SceneFigureState extends State<SceneFigure> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this, value: 1)..addStatusListener(_done);
  late Offset _from = widget.at;

  /// Steps on the way, a whole number, so that they end on both feet.
  int _steps = 0;

  /// True while they are being put in their new place without a walk, so that this
  /// does not count as an arrival.
  bool _placed = false;

  @override
  void didUpdateWidget(SceneFigure old) {
    super.didUpdateWidget(old);
    if (old.at == widget.at) return;
    final here = Offset.lerp(_from, old.at, _eased)!;
    final far = (widget.at - here).distance;
    // A scene that only changed its size has not moved anybody.
    if (context.calm || old.height != widget.height || far < widget.height * .06) {
      final arrives = _walk.isAnimating || far >= widget.height * .06;
      _from = widget.at;
      _placed = true;
      _walk.value = 1;
      _placed = false;
      if (arrives) afterFrame(this, widget.onArrive);
      return;
    }
    _from = here;
    _steps = math.max(1, (far / (widget.height * .24)).round());
    _walk
      ..duration = Duration(milliseconds: 260 + _steps * 190)
      ..forward(from: 0);
  }

  double get _eased => Curves.easeInOutSine.transform(_walk.value);

  void _done(AnimationStatus s) {
    if (s == AnimationStatus.completed && !_placed) widget.onArrive?.call();
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final h = w.height, over = h * .12, under = w.sitting ? h * .28 : h * .06, wide = h * .96;
    final picture = TweenAnimationBuilder<double>(
      tween: Tween(end: w.raise),
      duration: context.motion(const Duration(milliseconds: 420)),
      curve: Moves.ease,
      builder: (context, raise, _) => RepaintBoundary(
        child: CustomPaint(
          size: Size(wide, over + h + under),
          painter: _FigurePainter(
            w,
            raise,
            _walk,
            () => _eased * _steps,
            over,
            Ambient.of(context),
          ),
        ),
      ),
    );
    final body = w.onTap == null
        ? Semantics(
            label: w.label,
            excludeSemantics: true,
            child: IgnorePointer(child: picture),
          )
        : Press(onTap: w.onTap, label: w.label, child: picture);
    return AnimatedBuilder(
      animation: _walk,
      builder: (context, child) {
        final at = Offset.lerp(_from, w.at, _eased)!;
        final gone = w.leaves
            ? 1 - Curves.easeIn.transform(((_walk.value - .72) / .28).clamp(0, 1))
            : 1.0;
        return Positioned(
          left: at.dx - wide / 2,
          top: at.dy - over - (w.sitting ? h * (_seat - _feet + _tall) / _tall : h),
          child: gone < 1 ? Opacity(opacity: gone, child: child) : child!,
        );
      },
      child: body,
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.of, this.raise, this.walk, this.step, this.over, this.time)
    : super(repaint: Listenable.merge([walk, time]));
  final SceneFigure of;
  final double raise;
  final Animation<double> walk;
  final double Function() step;
  final double over;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value + of.seed % 23 * .61;
    final blink = t % (3.2 + of.seed % 5 * .4);
    final lids = of.asleep ? 1.0 : (blink < .16 ? math.sin(blink / .16 * math.pi) : 0.0);
    // Nobody stands like a post: the weight shifts, and feet dangle on a bench.
    final still = walk.value >= 1;
    final sway = math.sin(t * .9) * .035;
    paintFigure(
      canvas,
      Offset(
        size.width / 2,
        over + (of.sitting && still ? of.height * (_seat - _feet + _tall) / _tall : of.height),
      ),
      of.height,
      of.face,
      tone: of.tone,
      step: !still ? step() : (of.sitting && !of.asleep ? math.sin(t * 1.7) * .22 : sway),
      sitting: of.sitting && still,
      raise: raise,
      lids: lids,
      bag: of.bag,
      held: of.held,
    );
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.of.face != of.face ||
      old.of.height != of.height ||
      old.of.tone != of.tone ||
      old.of.sitting != of.sitting ||
      old.of.asleep != of.asleep ||
      old.raise != raise ||
      old.of.bag != of.bag ||
      old.of.held != of.held;
}
