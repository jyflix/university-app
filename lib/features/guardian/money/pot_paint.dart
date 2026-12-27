import 'dart:math' as math;

import '../../../core/core.dart';
import 'pot_sim.dart';
import 'purse_paint.dart';

const _clay = Color(0xFFD0603A),
    _clayDark = Color(0xFFA64527),
    _clayLight = Color(0xFFE88A5E),
    _lime = Color(0xFFFFF4E2);

/// The light in the room at a given hour. Call it with a colour to get that
/// colour as it looks then. [dim] darkens the room for the dark theme.
class RoomLight {
  RoomLight(double hour, {this.dim = 0}) : night = SkyTone.at(hour).night;
  final double night;
  final double dim;

  Color call(Color c) => Color.lerp(
    c,
    const Color(0xFF1A1230),
    night * .26 + dim * (1 - night * .4),
  )!.withValues(alpha: c.a);

  /// Things next to the lamp keep more of their colour.
  Color near(Color c) => Color.lerp(c, const Color(0xFF1A1230), dim * .3)!.withValues(alpha: c.a);

  @override
  bool operator ==(Object other) => other is RoomLight && other.night == night && other.dim == dim;

  @override
  int get hashCode => Object.hash(night, dim);
}

/// The wall of the guardian's front room, with a niche for the pot and a shelf.
class NichePainter extends CustomPainter {
  NichePainter(this.plan, this.light, this.time) : super(repaint: time);
  final PotPlan plan;
  final RoomLight light;
  final ValueNotifier<double> time;

  static const _wall = Color(0xFF187B78),
      _wallDeep = Color(0xFF10605F),
      _marigold = Color(0xFFFFA51F),
      _marigoldDeep = Color(0xFFE8730C);

  Path _arch(Rect r) {
    // Five scallops over straight sides.
    final spring = r.top + r.width * .42;
    final path = Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, spring);
    const n = 5;
    final mid = Offset(r.center.dx, spring), rx = r.width / 2, ry = spring - r.top;
    Offset on(int i) {
      final a = math.pi + math.pi * i / n;
      return mid + Offset(math.cos(a) * rx, math.sin(a) * ry);
    }

    for (var i = 1; i <= n; i++) {
      final to = on(i);
      path.arcToPoint(to, radius: Radius.circular((to - on(i - 1)).distance * .56));
    }
    return path
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light(_wall));
    // A painted border runs around the room above the shelf.
    final dado = plan.shelf - 26;
    canvas.drawRect(Rect.fromLTRB(0, dado, size.width, plan.shelf), p..color = light(_wallDeep));
    for (var x = 9.0; x < size.width; x += 18) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x, dado + 7),
          Offset(x + 6, dado + 13),
          Offset(x, dado + 19),
          Offset(x - 6, dado + 13),
        ], true),
        p..color = light(const Color(0xFF3FA39A)),
      );
    }

    final niche = plan.niche;
    final frame = _arch(
      Rect.fromLTRB(niche.left - 11, niche.top - 12, niche.right + 11, niche.bottom),
    );
    final hollow = _arch(niche);
    canvas
      ..drawPath(frame, p..color = light(const Color(0xFFF7E3BD)))
      ..drawPath(hollow, p..color = light.near(const Color(0xFFF7C65A)))
      ..save()
      ..clipPath(hollow)
      ..drawRect(
        Rect.fromLTRB(niche.left, niche.top, niche.left + niche.width * .13, niche.bottom),
        p..color = light.near(const Color(0xFFDC9A34)),
      )
      ..drawOval(
        Rect.fromCenter(center: plan.foot, width: plan.pot * 1.5, height: 20),
        p..color = light.near(const Color(0xFFD08C2A)),
      )
      ..restore();
    _garland(canvas, niche);
    // The shelf, and its front where the notes lie.
    canvas
      ..drawRect(
        Rect.fromLTRB(0, plan.shelf, size.width, size.height),
        p..color = light(const Color(0xFFB4713F)),
      )
      ..drawRect(
        Rect.fromLTRB(0, plan.shelf, size.width, plan.shelf + 13),
        p..color = light(const Color(0xFFD0905A)),
      );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = light(const Color(0xFF9A5C30)).withValues(alpha: .6);
    for (final (y, from, to) in const [
      (.3, .0, .34),
      (.44, .52, 1.0),
      (.7, .1, .62),
      (.88, .4, .96),
    ]) {
      final gy = plan.shelf + 13 + (size.height - plan.shelf - 13) * y;
      canvas.drawPath(
        Path()
          ..moveTo(size.width * from, gy)
          ..quadraticBezierTo(size.width * (from + to) / 2, gy + 4, size.width * to, gy),
        grain,
      );
    }
    if (light.night > 0) {
      // A lamp in the niche spills onto the wall, the shelf and the money.
      final glow = Rect.fromCircle(
        center: Offset(niche.center.dx, plan.shelf - niche.height * .3),
        radius: math.max(size.width * .8, niche.width * 1.3),
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFC15C).withValues(alpha: .3 * light.night),
              const Color(0x00FFC15C),
            ],
          ).createShader(glow),
      );
    }
  }

  /// Marigolds strung across the arch, stirring a little.
  void _garland(Canvas canvas, Rect niche) {
    final p = Paint();
    final left = Offset(niche.left - 6, niche.top + niche.width * .4),
        right = Offset(niche.right + 6, left.dy);
    void flower(Offset at, double r, bool deep) => canvas
      ..drawCircle(at, r, p..color = light.near(deep ? _marigoldDeep : _marigold))
      ..drawCircle(
        at - Offset(r * .2, r * .25),
        r * .55,
        p..color = light.near(deep ? const Color(0xFFFF9440) : const Color(0xFFFFC95C)),
      );
    const n = 15;
    for (var i = 0; i <= n; i++) {
      final x = i / n;
      final sway = math.sin(time.value * .9 + x * 3) * 1.6;
      final sag = 4 * x * (1 - x) * niche.width * .1;
      // The garland follows the arch loosely, so the money has room below.
      final rise = math.sin(x * math.pi) * niche.width * .34;
      flower(Offset.lerp(left, right, x)! + Offset(sway, sag - rise), 5.6, i.isOdd);
    }
    for (final (end, side) in [(left, 1.0), (right, -1.0)]) {
      for (var i = 1; i < 5; i++) {
        flower(
          end + Offset(math.sin(time.value * 1.1 + i * .35 + side) * i * .9, i * 10.0),
          5.2 - i * .3,
          i.isOdd,
        );
      }
    }
  }

  @override
  bool shouldRepaint(NichePainter old) =>
      old.light != light ||
      old.plan.size != plan.size ||
      old.plan.top != plan.top ||
      old.time != time;
}

/// The pot, the coins and notes to choose from, and the money on its way in.
class PotPainter extends CustomPainter {
  PotPainter(
    this.sim, {
    required this.plan,
    required this.light,
    required this.waiting,
    required this.scaler,
  }) : super(repaint: sim);
  final PotSim sim;
  final PotPlan plan;
  final RoomLight light;

  /// What is in the pot but not sent yet, written on a tag at its neck.
  final int waiting;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    for (final worth in purse) {
      final home = plan.home(worth);
      final note = isNote(worth);
      // More of the same lie beneath, so there is always one to take.
      for (final (dx, dy, turn)
          in note
              ? const [(3.0, 5.0, .05), (-2.0, 2.0, -.035), (0.0, 0.0, .0)]
              : const [(9.0, .0, .5), (.0, .0, -.12)]) {
        canvas
          ..save()
          ..translate(home.dx + dx, home.dy + dy)
          ..rotate(turn);
        if (note) {
          canvas.drawRect(
            Rect.fromCenter(
              center: const Offset(1, 3),
              width: plan.noteWide,
              height: plan.noteTall,
            ),
            Paint()..color = const Color(0xFF3A1D10).withValues(alpha: .16),
          );
        }
        paintPiece(canvas, worth, plan, light.near);
        canvas.restore();
      }
    }
    _pot(canvas);
    for (final p in sim.moving) {
      _piece(canvas, p);
    }
  }

  void _piece(Canvas canvas, Piece p) {
    canvas.save();
    if (p.sunk > 0) canvas.clipRect(Rect.fromLTRB(0, -200, plan.size.width, plan.slot.dy));
    canvas.translate(p.at.dx, p.at.dy);
    if (p.held) {
      canvas
        ..save()
        ..translate(4, 13)
        ..rotate(p.turn);
      final shade = Paint()..color = const Color(0xFF1E0F1C).withValues(alpha: .2);
      isNote(p.worth)
          ? canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: plan.noteWide, height: plan.noteTall),
              shade,
            )
          : canvas.drawCircle(Offset.zero, plan.coin, shade);
      canvas.restore();
    }
    canvas
      ..rotate(p.turn)
      ..scale(p.held ? 1.08 : 1);
    paintPiece(canvas, p.worth, plan, light.near, bend: p.bend);
    canvas.restore();
  }

  void _pot(Canvas canvas) {
    final h = plan.pot;
    final squash = sim.squash.clamp(-.12, .12);
    canvas
      ..save()
      ..translate(plan.foot.dx, plan.foot.dy)
      ..rotate(sim.rock * .35)
      ..scale(1 + squash * .6, 1 - squash);
    final body = Path()
      ..moveTo(-h * .3, 0)
      ..cubicTo(-h * .5, -h * .06, -h * .62, -h * .26, -h * .6, -h * .46)
      ..cubicTo(-h * .58, -h * .78, -h * .3, -h * .96, 0, -h)
      ..cubicTo(h * .3, -h * .96, h * .58, -h * .78, h * .6, -h * .46)
      ..cubicTo(h * .62, -h * .26, h * .5, -h * .06, h * .3, 0)
      ..close();
    final p = Paint();
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(0, -h * 1.02), width: h * .2, height: h * .16),
        p..color = light.near(_clayDark),
      )
      ..drawPath(body, p..color = light.near(_clay))
      ..save()
      ..clipPath(body)
      ..drawOval(
        Rect.fromLTWH(h * .1, -h * 1.1, h * .9, h * 1.32),
        p..color = light.near(_clayDark).withValues(alpha: .5),
      )
      ..drawOval(
        Rect.fromLTWH(-h * .5, -h * .84, h * .3, h * .24),
        p..color = light.near(_clayLight).withValues(alpha: .7),
      );
    _band(canvas, h);
    canvas.restore();
    // The slot grows a little while money is held over the pot.
    final lip = sim.over ? 1.16 : 1.0;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -h * .8), width: h * .46 * lip, height: h * .1 * lip),
          Radius.circular(h * .06),
        ),
        p..color = light.near(_clayLight),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(0, -h * .795),
            width: h * .39 * lip,
            height: h * .05 * lip,
          ),
          Radius.circular(h * .03),
        ),
        p..color = const Color(0xFF3A1710),
      );
    if (waiting > 0) _tag(canvas, h);
    canvas.restore();
  }

  void _band(Canvas canvas, double h) {
    final white = Paint()..color = light.near(_lime);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .024
      ..strokeJoin = StrokeJoin.round
      ..color = white.color;
    Offset at(double t, double y) => Offset(t * h * .62, y * h + (1 - t * t) * h * .06);
    Path along(double Function(int i) y) =>
        Path()..addPolygon([for (var i = 0; i <= 16; i++) at(-1 + i / 8, y(i))], false);
    canvas
      ..drawPath(along((i) => i.isEven ? -.33 : -.43), line)
      ..drawPath(along((_) => -.49), line)
      ..drawPath(along((_) => -.27), line);
    for (var i = 0; i <= 8; i++) {
      canvas.drawCircle(at(-1 + i / 4, -.555), h * .021, white);
      canvas.drawCircle(at(-1 + (i + .5) / 4, -.2), h * .03, white);
    }
  }

  /// The tag with the sum that waits in the pot. It hangs from the knob on a
  /// thread.
  void _tag(Canvas canvas, double h) {
    final text = TextPainter(
      text: TextSpan(text: '+${Fmt.rupees(waiting)}', style: T.figure.size(19).tint(Hues.slipInk)),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.15),
    )..layout();
    final from = Offset(-h * .08, -h * 1.04);
    final hang = Offset(-h * .5, -h * .7);
    canvas
      ..drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(-h * .34, -h * 1.02, hang.dx, hang.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFE0482E),
      )
      ..save()
      ..translate(hang.dx, hang.dy)
      ..rotate(-.1 - sim.rock * 1.4);
    final box = Rect.fromLTWH(-text.width / 2 - 10, -5, text.width + 20, text.height + 18);
    final paper = Path()
      ..moveTo(0, box.top - 5)
      ..lineTo(box.right, box.top + 6)
      ..lineTo(box.right, box.bottom)
      ..lineTo(box.left, box.bottom)
      ..lineTo(box.left, box.top + 6)
      ..close();
    canvas
      ..drawPath(
        paper.shift(const Offset(1.5, 3)),
        Paint()..color = const Color(0xFF3A1D10).withValues(alpha: .28),
      )
      ..drawPath(paper, Paint()..color = Paper.canary.day)
      ..drawCircle(Offset.zero, 2.4, Paint()..color = const Color(0xFF7A5A2A));
    text.paint(canvas, Offset(-text.width / 2, 8));
    canvas.restore();
  }

  @override
  bool shouldRepaint(PotPainter old) =>
      old.light != light ||
      old.waiting != waiting ||
      old.plan.size != plan.size ||
      old.plan.top != plan.top ||
      old.sim != sim ||
      old.scaler != scaler;
}
