import 'dart:math' as math;

import '../../../../core/core.dart';
import '../food/dish_art.dart';
import '../room/life_painter.dart' show paintSteam;
import '../room/room_tag.dart';

/// A token on the kitchen's rail.
typedef RailToken = ({int number, bool mine, bool cooking});

/// Where the things that move once are. The widget runs them, 0 to 1.
class KitchenMotion {
  /// The tray on its way from the menu, through the hatch.
  double arrive = 1;

  /// Food sliding out onto the ledge.
  double serve = 0;

  /// The bell, struck once.
  double ring = 1;
}

/// The hatch of the Annapurna kitchen. The cook, the rail and the stove show
/// where the order is.
class KitchenPainter extends CustomPainter {
  KitchenPainter({required this.status, required this.dishes, required this.rail, required this.cook, required this.dark, required this.motion, required this.time, required this.ink, required Listenable moved}) : super(repaint: Listenable.merge([time, moved]));
  final OrderStatus status;
  final List<String> dishes;
  final List<RailToken> rail;
  final Face cook;
  final bool dark;
  final KitchenMotion motion;
  final ValueNotifier<double> time;
  final TagInk ink;

  static const height = 262.0;

  static const _steel = Color(0xFFDDE3EA), _steelMid = Color(0xFFB4BEC9), _steelDeep = Color(0xFF7F8B99), _shine = Color(0xFFF8FBFD);

  Color _on(Color c) => dark ? Color.lerp(c, const Color(0xFF1B1533), .16)! : c;

  /// Bottom of the opening, where the ledge begins.
  double _sill(Size s) => s.height - 36;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final hole = RRect.fromLTRBAndCorners(12, 10, size.width - 12, _sill(size), topLeft: const Radius.circular(30), topRight: const Radius.circular(30));
    canvas
      ..drawRRect(hole.inflate(9), Paint()..color = _on(_steelDeep))
      ..drawRRect(hole.inflate(7.5), Paint()..color = _on(_steel))
      ..drawRRect(hole.inflate(1.5), Paint()..color = _on(_steelDeep))
      ..save()
      ..clipRRect(hole);
    _wall(canvas, size);
    _shelf(canvas, size);
    _rail(canvas, size, t);
    _cookAndStove(canvas, size, t);
    canvas.restore();
    _ledge(canvas, size);
    if (motion.serve > 0) _served(canvas, size, t);
    _bell(canvas, size, t);
    if (motion.arrive < 1) _tray(canvas, size, hole);
  }

  void _wall(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = _on(const Color(0xFF2F8079)));
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = _on(const Color(0xFF3E9289));
    for (var y = 24.0; y < s.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
    for (var x = s.width / 2 % 30; x < s.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), line);
    }
    // The warm lamp over the pass.
    final c = Offset(s.width * .5, 20);
    canvas.drawCircle(c, s.width * .62, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD98A).withValues(alpha: .42), const Color(0x00FFD98A)]).createShader(Rect.fromCircle(center: c, radius: s.width * .62)));
  }

  /// Jars of spice on the right, above the stove.
  void _shelf(Canvas canvas, Size s) {
    final y = _sill(s) - 104.0, l = s.width * .63;
    canvas.drawRRect(RRect.fromLTRBR(l, y, s.width, y + 5, const Radius.circular(2)), Paint()..color = _on(const Color(0xFFBE7A4B)));
    const fills = [Color(0xFFE8A51E), Color(0xFFD8301F), Color(0xFF8E5B2E), Color(0xFF7FA83A), Color(0xFFF6E7C8)];
    for (var i = 0; i < 5; i++) {
      final r = Rect.fromLTWH(l + 8 + i * 22.0, y - 23, 17, 23);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = _on(const Color(0xFFE6F1F0)))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(r.left + 1.6, r.top + 7.0 + i % 3 * 2, r.right - 1.6, r.bottom - 1.6), const Radius.circular(2)), Paint()..color = _on(fills[i]))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left - .6, r.top - 3, r.width + 1.2, 5), const Radius.circular(2)), Paint()..color = _on(const Color(0xFFE0452A)));
    }
  }

  void _rail(Canvas canvas, Size s, double t) {
    const y = 32.0;
    canvas
      ..drawRect(Rect.fromLTRB(0, y - 4, s.width, y + 2), Paint()..color = _on(_steelMid))
      ..drawRect(Rect.fromLTRB(0, y - 4, s.width, y - 2), Paint()..color = _on(_shine));
    final fresh = Curves.easeOutBack.transform(((motion.arrive - .82) / .18).clamp(0.0, 1.0));
    var x = 30.0;
    for (final (i, o) in rail.indexed) {
      final w = o.mine ? 40.0 : 27.0, h = o.mine ? 44.0 : 32.0;
      if (x + w > s.width - 24) break;
      final swing = math.sin(t * 1.4 + i * 1.7) * .03 + (o.cooking ? math.sin(t * 3 + i) * .03 : 0);
      canvas
        ..save()
        ..translate(x + w / 2, y)
        ..rotate(swing);
      if (o.mine) canvas.scale(fresh.clamp(.01, 1.2));
      final slip = Rect.fromLTWH(-w / 2, -1, w, h);
      final paper = o.mine ? Paper.pink.day : Color.lerp(Paper.pink.day, const Color(0xFF8E6B8C), .3)!;
      canvas
        ..drawRect(slip.shift(const Offset(1, 2.5)), Paint()..color = const Color(0x401C1030))
        ..drawRect(slip, Paint()..color = _on(paper));
      final words = ink.of('${o.number}', o.mine ? 22 : 14.5);
      words.paint(canvas, Offset(-words.width / 2, slip.center.dy - words.height / 2 + 1));
      canvas
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, -1), width: 12, height: 8), const Radius.circular(2)), Paint()..color = _on(_steelDeep))
        ..restore();
      x += w + 9;
    }
  }

  void _cookAndStove(Canvas canvas, Size s, double t) {
    final counter = _sill(s) - 15;
    final cooking = status == OrderStatus.cooking;
    final stove = Offset(s.width * .73, counter);
    final at = s.width * .36;
    final bob = cooking ? math.sin(t * 4.2) * 1.6 : math.sin(t * 1.2) * .8;
    // Leans in to look when something is ready.
    final lean = motion.serve * .06;
    const k = 1.16;
    canvas
      ..save()
      ..translate(at, counter + 4)
      ..rotate(lean)
      ..scale(k)
      ..translate(-50, -100 + bob / k);
    final blink = (t + .4) % 4.3;
    paintFace(canvas, cook, lids: blink < .12 ? 1 : 0);
    canvas.restore();

    _stove(canvas, stove, t, cooking);

    // The arm with the ladle, over the pan.
    final stir = cooking ? Offset(math.cos(t * 3.4) * 13, math.sin(t * 3.4) * 4) : const Offset(-34, 6);
    final hand = Offset(stove.dx - 26, counter - 62) + stir;
    final shoulder = Offset(at + 44, counter - 14 + bob);
    final sleeve = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 17
      ..color = _on(const Color(0xFFE9E4DA));
    final elbow = Offset((shoulder.dx + hand.dx) / 2 + 2, math.max(shoulder.dy, hand.dy) + 10);
    final arm = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(elbow.dx, elbow.dy, hand.dx, hand.dy);
    canvas
      ..drawLine(hand + const Offset(-3, -10), hand + const Offset(16, 28), Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = _on(_steelMid))
      ..drawPath(arm, sleeve)
      ..drawCircle(hand, 8.5, Paint()..color = _on(const Color(0xFFA96E45)))
      ..drawRect(Rect.fromLTRB(0, counter, s.width, s.height), Paint()..color = _on(_steelDeep))
      ..drawRect(Rect.fromLTRB(0, counter, s.width, counter + 3), Paint()..color = _on(_steelMid));
  }

  void _stove(Canvas canvas, Offset foot, double t, bool cooking) {
    canvas.drawRRect(RRect.fromLTRBR(foot.dx - 50, foot.dy - 13, foot.dx + 50, foot.dy + 4, const Radius.circular(4)), Paint()..color = _on(const Color(0xFF3B3350)));
    canvas.drawCircle(foot + const Offset(-34, -5), 3, Paint()..color = _on(const Color(0xFFF2B21E)));
    if (cooking) {
      for (var i = 0; i < 6; i++) {
        final x = foot.dx - 27 + i * 11;
        final h = 14 + 5 * math.sin(t * 11 + i * 2.3);
        void flame(double k, Color c) => canvas.drawPath(
            Path()
              ..moveTo(x - 6 * k, foot.dy - 13)
              ..quadraticBezierTo(x - 7 * k, foot.dy - 13 - h * .5 * k, x + math.sin(t * 9 + i) * 2, foot.dy - 13 - h * k)
              ..quadraticBezierTo(x + 7 * k, foot.dy - 13 - h * .5 * k, x + 6 * k, foot.dy - 13)
              ..close(),
            Paint()..color = c);
        flame(1, const Color(0xFFF27A1E));
        flame(.6, const Color(0xFFFFD65C));
      }
    }
    final rim = foot.dy - 48;
    if (cooking) {
      // Tossed out of the pan and caught again.
      const bits = [Color(0xFFE59B3B), Color(0xFFD8301F), Color(0xFF5DAE4B), Color(0xFFFFE07A), Color(0xFFC85C94)];
      for (var i = 0; i < 9; i++) {
        final life = (t * .95 + i * .137) % 1;
        final x = foot.dx + (i - 4) * 6 + (i.isEven ? 7 : -7) * life;
        final y = rim + 6 - math.sin(life * math.pi) * (24 + i % 4 * 9);
        canvas
          ..save()
          ..translate(x, y)
          ..rotate(life * 7 + i)
          ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-4, -3, 4, 3), const Radius.circular(2)), Paint()..color = bits[i % 5])
          ..restore();
      }
      paintSteam(canvas, Offset(foot.dx, rim - 20), t, 1.9, const Color(0xCCFFFFFF));
    }
    final handle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = _on(const Color(0xFF2B2438));
    canvas
      ..drawArc(Rect.fromCircle(center: Offset(foot.dx - 47, rim + 5), radius: 7), 1.2, 4.2, false, handle)
      ..drawArc(Rect.fromCircle(center: Offset(foot.dx + 47, rim + 5), radius: 7), -2.3, 4.2, false, handle)
      ..drawPath(
          Path()
            ..moveTo(foot.dx - 45, rim)
            ..cubicTo(foot.dx - 40, foot.dy - 14, foot.dx - 18, foot.dy - 16, foot.dx, foot.dy - 16)
            ..cubicTo(foot.dx + 18, foot.dy - 16, foot.dx + 40, foot.dy - 14, foot.dx + 45, rim)
            ..close(),
          Paint()..color = _on(const Color(0xFF453C58)))
      ..drawPath(
          Path()
            ..moveTo(foot.dx - 36, rim + 6)
            ..quadraticBezierTo(foot.dx - 30, foot.dy - 21, foot.dx - 14, foot.dy - 20),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeCap = StrokeCap.round
            ..color = _on(const Color(0xFF6E6484)))
      ..drawRRect(RRect.fromLTRBR(foot.dx - 47, rim - 3, foot.dx + 47, rim + 2, const Radius.circular(2.5)), Paint()..color = _on(const Color(0xFF5B5172)));
  }

  void _ledge(Canvas canvas, Size s) {
    final y = _sill(s);
    canvas
      ..drawRRect(RRect.fromLTRBR(8, y + 14, s.width - 8, s.height, const Radius.circular(6)), Paint()..color = _on(const Color(0xFF3B3350)))
      ..drawRRect(RRect.fromLTRBR(18, s.height - 12, s.width - 18, s.height - 5, const Radius.circular(3.5)), Paint()..color = const Color(0xFF120D1C))
      ..drawRRect(RRect.fromLTRBR(-2, y - 3, s.width + 2, y + 17, const Radius.circular(5)), Paint()..color = _on(_steelDeep))
      ..drawRRect(RRect.fromLTRBR(-2, y - 3, s.width + 2, y + 13, const Radius.circular(5)), Paint()..color = _on(_steel))
      ..drawRect(Rect.fromLTRB(4, y - .5, s.width - 4, y + 2.5), Paint()..color = _on(_shine));
  }

  void _served(Canvas canvas, Size s, double t) {
    final n = math.min(dishes.length, 3);
    final y = _sill(s) - 26;
    final slide = motion.serve;
    for (var i = 0; i < n; i++) {
      final own = ((slide - i * .14) / .72).clamp(0.0, 1.0);
      if (own == 0) continue;
      final x = s.width * .5 + (i - (n - 1) / 2) * 76 - (1 - own) * 120;
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y + 29), width: 66, height: 9), Paint()..color = const Color(0x331C1030));
      paintDish(canvas, dishes[i], Offset(x, y - (1 - own) * 22), 35 * (.7 + .3 * own));
      if (own == 1) paintSteam(canvas, Offset(x, y - 34), t + i, 1.5, const Color(0xB3FFFFFF));
    }
  }

  void _bell(Canvas canvas, Size s, double t) {
    final foot = Offset(s.width - 34, _sill(s) - 3);
    final hit = motion.ring;
    final shake = hit < 1 ? math.sin(hit * 60) * (1 - hit) * 2.4 : 0.0;
    if (hit < 1) {
      final wave = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final life = (hit * 2.4 - i * .3).clamp(0.0, 1.0);
        if (life <= 0 || life >= 1) continue;
        wave.color = const Color(0xFFFFE08A).withValues(alpha: 1 - life);
        final r = 18 + life * 34;
        for (final a in const [-2.5, -1.0]) {
          canvas.drawArc(Rect.fromCircle(center: foot - const Offset(0, 10), radius: r), a, .75, false, wave);
        }
      }
    }
    canvas
      ..save()
      ..translate(foot.dx + shake, foot.dy)
      ..drawRRect(RRect.fromLTRBR(-17, -4, 17, 0, const Radius.circular(2)), Paint()..color = _on(const Color(0xFF3B3350)))
      ..drawPath(
          Path()
            ..moveTo(-14, -4)
            ..cubicTo(-14, -20, 14, -20, 14, -4)
            ..close(),
          Paint()..color = _on(const Color(0xFFF2B93B)))
      ..drawPath(
          Path()
            ..moveTo(4, -15)
            ..cubicTo(11, -13, 14, -10, 14, -4)
            ..lineTo(5, -4)
            ..close(),
          Paint()..color = _on(const Color(0xFFC4830F)))
      ..drawRRect(RRect.fromLTRBR(-2.4, -21 + (hit < .08 ? 3 : 0), 2.4, -15, const Radius.circular(1.6)), Paint()..color = _on(const Color(0xFFC4830F)))
      ..drawCircle(const Offset(-6, -11), 2.2, Paint()..color = _on(const Color(0xFFFFE9A8)))
      ..restore();
  }

  /// Slides up from where the menu left it, lands on the ledge, and goes over
  /// the counter to the cook.
  void _tray(Canvas canvas, Size s, RRect hole) {
    final a = motion.arrive;
    final glide = Curves.easeInOutCubic.transform((a / .6).clamp(0.0, 1.0));
    final over = Curves.easeIn.transform(((a - .64) / .22).clamp(0.0, 1.0));
    if (over >= 1) return;
    final sill = _sill(s);
    final w = s.width * (1 - .4 * glide - .2 * over);
    final h = w * .3;
    final center = Offset(s.width / 2, sill + 470 * (1 - glide) - h * .5 * glide - 26 * math.sin(over * math.pi) + 74 * over);
    canvas.save();
    if (over > 0) canvas.clipRect(Rect.fromLTRB(0, 0, s.width, sill - 12));
    canvas
      ..translate(center.dx, center.dy)
      ..rotate(math.sin(glide * math.pi) * -.04);
    final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), Radius.circular(h * .2));
    canvas
      ..drawRRect(body.shift(Offset(0, h * .05)), Paint()..color = _on(_steelDeep))
      ..drawRRect(body, Paint()..color = _on(_steelMid))
      ..drawRRect(body.deflate(1.6), Paint()..color = _on(_steel));
    final n = dishes.length.clamp(3, 6);
    final cell = (w - 12) / n;
    for (var i = 0; i < n; i++) {
      final c = Offset(-w / 2 + 6 + cell * (i + .5), 0);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: cell - 5, height: h - 12), Radius.circular(h * .14)), Paint()..color = _on(const Color(0xFFC3CDD6)));
      if (i < dishes.length) paintDish(canvas, dishes[i], c, math.min(cell - 5, h - 8) * .47);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(KitchenPainter old) => true;
}
