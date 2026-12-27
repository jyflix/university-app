import 'dart:math' as math;

import '../../../core/core.dart';
import 'room_plan.dart';

/// The view through the doorway: the hills, the lawn, a neem tree that never
/// stops dropping leaves, and the long bench. The people are drawn over it.
class VerandaPainter extends CustomPainter {
  VerandaPainter(this.plan, this.tone, this.hour, this.time) : super(repaint: time);
  final RoomPlan plan;
  final SkyTone tone;
  final double hour;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final o = plan.opening, t = time.value;
    final p = Paint();
    canvas
      ..save()
      ..clipRect(o)
      ..drawRect(
        o,
        p
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone.top, tone.middle, tone.low],
          ).createShader(o),
      );
    p.shader = null;
    final view = Size(o.width, o.height);
    canvas
      ..save()
      ..translate(o.left, o.top);
    if (tone.night > .5) {
      final d = Dice(4);
      for (var i = 0; i < 16; i++) {
        canvas.drawCircle(
          Offset(d.unit() * view.width, d.unit() * view.height * .5),
          .7 + d.unit(),
          p
            ..color = const Color(0xFFFFF4E2)
                .withValues(alpha: tone.night * (.5 + .4 * math.sin(t + i))),
        );
      }
    }
    final ground = plan.porch - o.top - plan.person * .1;
    paintCloud(
      canvas,
      Offset(view.width * (.62 + .03 * math.sin(t * .05)), view.height * .2),
      view.width * .24,
      tone.on(const Color(0xFFFFFFFF)).withValues(alpha: .7),
    );
    paintHills(canvas, Size(view.width, ground), tone, y: view.height * .5, layers: 2, seed: 5);
    paintBlock(
      canvas,
      Rect.fromLTRB(view.width * .64, view.height * .27, view.width * .98, ground),
      tone,
      const Block(wall: Color(0xFFE9A08B), floors: 2, bays: 4, seed: 6),
      far: .28,
    );
    canvas
      ..drawRect(
        Rect.fromLTRB(0, ground - view.height * .11, view.width, view.height),
        p..color = tone.on(const Color(0xFF7DB46C)),
      )
      ..restore();
    _tree(canvas, o, p);
    _porch(canvas, o, p);
    _leaves(canvas, o, p, t);
    canvas.restore();
  }

  void _tree(Canvas canvas, Rect o, Paint p) {
    final w = o.width, h = o.height;
    final foot = Offset(o.left + w * .19, plan.porch - plan.person * .08);
    final bark = tone.on(const Color(0xFF6B4A3A));
    final trunk = Path()
      ..moveTo(foot.dx - w * .042, foot.dy)
      ..cubicTo(
        foot.dx - w * .02,
        foot.dy - h * .2,
        foot.dx - w * .035,
        foot.dy - h * .4,
        foot.dx - w * .01,
        o.top,
      )
      ..lineTo(foot.dx + w * .035, o.top)
      ..cubicTo(
        foot.dx + w * .02,
        foot.dy - h * .4,
        foot.dx + w * .02,
        foot.dy - h * .2,
        foot.dx + w * .05,
        foot.dy,
      )
      ..close();
    canvas
      ..drawPath(trunk, p..color = bark)
      ..drawPath(
        Path()
          ..moveTo(foot.dx + w * .01, foot.dy - h * .42)
          ..quadraticBezierTo(foot.dx + w * .1, foot.dy - h * .62, foot.dx + w * .24, o.top)
          ..lineTo(foot.dx + w * .29, o.top)
          ..quadraticBezierTo(
            foot.dx + w * .13,
            foot.dy - h * .54,
            foot.dx + w * .02,
            foot.dy - h * .3,
          )
          ..close(),
        p,
      );
    // Three tones of leaves hang into the picture from above.
    for (final (i, c) in const [Color(0xFF2F6E4A), Color(0xFF3F8A52), Color(0xFF5DA65F)].indexed) {
      final crown = Path();
      for (var k = 0; k < 9; k++) {
        final x = o.left + w * (-.02 + k * .092 + i * .02);
        final low = h * (.24 - i * .06) * (1 - .42 * (k / 8)) + math.sin(k * 2.3 + i) * h * .035;
        crown.addOval(
          Rect.fromCenter(center: Offset(x, o.top + low * .45), width: w * .17, height: low * 1.25),
        );
      }
      canvas.drawPath(crown, p..color = tone.on(c));
    }
  }

  void _porch(Canvas canvas, Rect o, Paint p) {
    final top = plan.porch - plan.person * .11, w = o.width;
    canvas
      ..drawRect(
        Rect.fromLTRB(o.left, top, o.right, o.bottom),
        p..color = tone.on(const Color(0xFFD98B62)),
      )
      ..drawRect(
        Rect.fromLTRB(o.left, top, o.right, top + 3),
        p..color = tone.on(const Color(0xFFF2B58E)),
      );
    for (var i = 1; i < 6; i++) {
      final x = o.left + w * i / 6;
      canvas.drawLine(
        Offset(x + (x - o.center.dx) * .02, top + 3),
        Offset(x + (x - o.center.dx) * .14, o.bottom),
        p
          ..color = tone.on(const Color(0xFFC4764F))
          ..strokeWidth = 1.2,
      );
    }
    // The bench: a back rail, two slats and the seat.
    final l = plan.slot(0).dx - plan.person * .42,
        r = o.right + 12,
        y = plan.bench,
        wood = tone.on(const Color(0xFFB06A3C)),
        light = tone.on(const Color(0xFFD08C55));
    for (final x in [l + 8, o.left + w * .66, o.right - 6]) {
      canvas.drawRect(
        Rect.fromLTWH(x - 2.5, y - plan.person * .3, 5, plan.porch - y + plan.person * .3),
        p..color = tone.on(const Color(0xFF7E4A2B)),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          l,
          y - plan.person * .32,
          r,
          y - plan.person * .22,
          const Radius.circular(3),
        ),
        p..color = wood,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          l,
          y - plan.person * .17,
          r,
          y - plan.person * .08,
          const Radius.circular(3),
        ),
        p..color = wood,
      )
      ..drawRRect(
        RRect.fromLTRBR(l - 4, y - 2, r, y + 5, const Radius.circular(3)),
        p..color = light,
      );
  }

  void _leaves(Canvas canvas, Rect o, Paint p, double t) {
    final d = Dice(21);
    for (var i = 0; i < 7; i++) {
      final wait = 9 + d.unit() * 7,
          start = d.unit() * wait,
          x0 = d.unit() * .5,
          turn = d.unit() * 6;
      final k = ((t + start) % wait) / wait;
      // They swing like a feather, slower at the ends of each swing.
      final x = o.left + o.width * (x0 + k * .16) + math.sin(k * 15 + turn) * 11;
      final y = o.top + o.height * (.12 + .86 * k);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(math.cos(k * 15 + turn) * .9 + .4)
        ..drawPath(
          Path()
            ..moveTo(-4.4, 0)
            ..quadraticBezierTo(0, -3, 4.6, 0)
            ..quadraticBezierTo(0, 3, -4.4, 0),
          p
            ..color = tone
                .on(i.isEven ? const Color(0xFFB9C94E) : const Color(0xFF7DB04C))
                .withValues(alpha: k > .94 ? (1 - k) / .06 : 1),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(VerandaPainter old) =>
      old.plan != plan || old.tone != tone || old.hour != hour;
}

/// The lamp of the veranda and the cat, both in front of the people.
class PorchPainter extends CustomPainter {
  PorchPainter(this.plan, this.tone, this.time, {required this.woken}) : super(repaint: time);
  final RoomPlan plan;
  final SkyTone tone;
  final ValueNotifier<double> time;

  /// When the cat was last touched, in seconds on the clock [time].
  final double woken;

  @override
  void paint(Canvas canvas, Size size) {
    final o = plan.opening, t = time.value;
    final p = Paint();
    canvas
      ..save()
      ..clipRect(o);
    final lamp = Offset(o.left + o.width * .64, o.top + 7);
    if (tone.night > .1) {
      final cone = Path()
        ..addPolygon([
          lamp,
          Offset(o.right + 20, o.bottom),
          Offset(o.left + o.width * .12, o.bottom),
        ], true);
      canvas.drawPath(
        cone,
        p
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFD98A).withValues(alpha: .6 * tone.night),
              const Color(0x00FFD98A),
            ],
          ).createShader(o),
      );
      p.shader = null;
    }
    canvas
      ..drawLine(
        Offset(lamp.dx, o.top),
        lamp,
        p
          ..color = const Color(0xFF3B2A33)
          ..strokeWidth = 1.6,
      )
      ..drawPath(
        Path()..addPolygon([
          lamp + const Offset(-9, 7),
          lamp + const Offset(9, 7),
          lamp + const Offset(4, -1),
          lamp + const Offset(-4, -1),
        ], true),
        p..color = tone.on(const Color(0xFF2F7D5B)),
      )
      ..drawCircle(
        lamp + const Offset(0, 8),
        3.6,
        p..color = Color.lerp(const Color(0xFFFFF4E2), const Color(0xFFFFD35C), tone.night)!,
      );
    _cat(canvas, p, t);
    canvas.restore();
  }

  void _cat(Canvas canvas, Paint p, double t) {
    final since = t - woken;
    // The cat lifts its head at once, and goes back to sleep after three
    // seconds.
    final up = since < 0 || since > 4
        ? 0.0
        : Curves.easeOutBack.transform((since / .3).clamp(0, 1)) *
              (1 - Curves.easeInOut.transform(((since - 3) / 1).clamp(0, 1)));
    final fur = tone.on(const Color(0xFFF0A04B)),
        stripe = tone.on(const Color(0xFFC97328)),
        cream = tone.on(const Color(0xFFFFF4E2));
    final breath = math.sin(t * 1.5) * .5;
    canvas
      ..save()
      ..translate(plan.cat.dx, plan.cat.dy)
      ..scale(plan.person / 86);
    final tail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = stripe;
    final wag = math.sin(t * (up > .1 ? 9 : 1.1)) * (up > .1 ? 5 : 2);
    canvas
      ..drawPath(
        Path()
          ..moveTo(17, -5)
          ..quadraticBezierTo(29, -4 - 10 * up, 27 + wag, -11 - 15 * up),
        tail,
      )
      ..drawPath(
        Path()
          ..moveTo(-15, 0)
          ..cubicTo(-19, -14 - breath, -2, -17 - breath, 8, -15 - breath)
          ..cubicTo(20, -13, 23, 0, 18, 0)
          ..close(),
        p..color = fur,
      );
    for (final x in const [2.0, 8.0, 14.0]) {
      canvas.drawLine(
        Offset(x, -15 - breath),
        Offset(x + 1.5, -9),
        p
          ..color = stripe
          ..strokeWidth = 2.2,
      );
    }
    canvas
      ..translate(-13, -9 - 9 * up)
      ..rotate(.18 * (1 - up))
      ..drawPath(
        Path()..addPolygon(const [Offset(-8, -4), Offset(-7, -13), Offset(-1, -7)], true),
        p..color = fur,
      )
      ..drawPath(Path()..addPolygon(const [Offset(8, -4), Offset(7, -13), Offset(1, -7)], true), p)
      ..drawOval(Rect.fromCenter(center: Offset.zero, width: 19, height: 15.5), p)
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 3.4), width: 9, height: 6),
        p..color = cream,
      )
      ..drawCircle(const Offset(0, 1.6), 1.1, p..color = stripe);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF241C30);
    for (final x in const [-4.4, 4.4]) {
      if (up > .3) {
        canvas.drawCircle(Offset(x, -1.4), 1.7, p..color = const Color(0xFF241C30));
      } else {
        canvas.drawArc(
          Rect.fromCenter(center: Offset(x, -1.8), width: 4.4, height: 3.2),
          .3,
          2.5,
          false,
          ink,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PorchPainter old) =>
      old.plan != plan || old.tone != tone || old.woken != woken;
}
