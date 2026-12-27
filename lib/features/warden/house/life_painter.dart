import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'house_layout.dart';
import 'house_painter.dart';

/// Everything around the house that always moves a little: the washing and the
/// cat on the roof, the parijat tree and the flowers it drops, and the moths
/// around the lamp over the door.
class LifePainter extends CustomPainter {
  LifePainter({
    required this.layout,
    required this.tone,
    required this.hour,
    required this.time,
    required this.sheets,
  }) : super(repaint: time);
  final HouseLayout layout;
  final SkyTone tone;
  final double hour;
  final ValueNotifier<double> time;

  /// The colours of the washing on the line. It belongs to the people on the
  /// top floor.
  final List<Color> sheets;

  final _p = Paint();

  /// How far the tree is in flower, from 0 to 1. Parijat opens in the evening
  /// and drops all its flowers by the morning.
  double get _bloom => hour >= 18 || hour < 5
      ? 1
      : (hour < 8 ? 1 - (hour - 5) / 3 : (hour > 16.5 ? (hour - 16.5) / 1.5 : 0));

  static final Path _flower = _star();

  static Path _star() {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      p.addOval(Rect.fromCircle(center: Offset(math.cos(a), math.sin(a)) * .62, radius: .4));
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    _washing(canvas, t);
    _cat(canvas, t);
    _tree(canvas, size, t);
    _fallen(canvas, size);
    _falling(canvas, size, t);
    _lamp(canvas, t);
  }

  void _washing(Canvas canvas, double t) {
    final l = layout;
    final from = Offset(l.bay(4) + 2, l.top - 24), to = Offset(l.right - 7, l.top - 25);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = tone.on(const Color(0xFF5D5570));
    final sag = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo((from.dx + to.dx) / 2, from.dy + 6, to.dx, to.dy);
    canvas
      ..drawLine(from - const Offset(0, 2), Offset(from.dx, l.top - 5), line)
      ..drawLine(to - const Offset(0, 2), Offset(to.dx, l.top - 5), line)
      ..drawPath(sag, line..strokeWidth = .9);
    final n = sheets.length;
    final wide = (to.dx - from.dx - 10) / n;
    for (var i = 0; i < n; i++) {
      final k = (i + .5) / n;
      final x = from.dx + 5 + wide * i, y = from.dy + 6 * 2 * k * (1 - k);
      final w = wide * (.62 + (i * 37 % 10) * .02), h = 9.0 + (i * 53 % 7);
      final blow = math.sin(t * 1.5 + i * .9) * 1.7 + math.sin(t * .37) * 1.6;
      final cloth = Path()
        ..moveTo(x, y)
        ..lineTo(x + w, y)
        ..quadraticBezierTo(x + w + blow * .4, y + h * .5, x + w + blow, y + h)
        ..quadraticBezierTo(x + w * .5 + blow, y + h + math.sin(t * 2 + i) * 1.4, x + blow, y + h)
        ..quadraticBezierTo(x + blow * .4, y + h * .5, x, y)
        ..close();
      canvas
        ..drawPath(cloth, _p..color = tone.on(sheets[i]))
        ..drawRect(Rect.fromLTWH(x + 1, y - 1, 1.6, 2.6), _p..color = tone.on(HouseColor.cream))
        ..drawRect(Rect.fromLTWH(x + w - 2.6, y - 1, 1.6, 2.6), _p);
    }
  }

  /// The cat that sits on the roof and wags its tail.
  void _cat(Canvas canvas, double t) {
    final at = Offset(layout.bay(2) + 6, layout.top - 5.5);
    final coat = _p..color = tone.on(const Color(0xFF3B2F3E));
    final wag = math.sin(t * 1.3) * 3.4 * (math.sin(t * .4) > 0 ? 1 : .25);
    canvas
      ..drawPath(
        Path()
          ..moveTo(at.dx - 5, at.dy)
          ..quadraticBezierTo(at.dx - 5.5, at.dy - 9, at.dx, at.dy - 11)
          ..quadraticBezierTo(at.dx + 5, at.dy - 8, at.dx + 5, at.dy)
          ..close(),
        coat,
      )
      ..drawCircle(at + const Offset(.6, -12.6), 4, coat)
      ..drawPath(
        Path()
          ..moveTo(at.dx - 3.2, at.dy - 14)
          ..lineTo(at.dx - 2.6, at.dy - 18.4)
          ..lineTo(at.dx + .4, at.dy - 16)
          ..lineTo(at.dx + 3.8, at.dy - 18.4)
          ..lineTo(at.dx + 4.4, at.dy - 14)
          ..close(),
        coat,
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - 4, at.dy - 1)
          ..cubicTo(at.dx - 9, at.dy + 1, at.dx - 8 - wag, at.dy + 6, at.dx - 9 - wag, at.dy + 10),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..color = coat.color,
      );
    if (t % 5 > .16) {
      final eye = Paint()
        ..color = Color.lerp(const Color(0xFFF2C14E), const Color(0xFFFFE28A), tone.night)!;
      canvas
        ..drawCircle(at + const Offset(-.9, -13), .8, eye)
        ..drawCircle(at + const Offset(2.2, -13), .8, eye);
    }
  }

  /// How tall the tree is. It stops below the roof, however high the house.
  double get _high => math.min((layout.ground - layout.top) * .74, 250);

  Offset _crown(double t) =>
      Offset(layout.size.width + 4 + math.sin(t * .5) * 1.4, layout.ground - _high * .72);

  void _tree(Canvas canvas, Size size, double t) {
    final g = layout.ground, h = _high, c = _crown(t);
    final bark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF6E5648));
    final foot = Offset(size.width - 9, g + 9);
    canvas
      ..drawPath(
        Path()
          ..moveTo(foot.dx, foot.dy)
          ..quadraticBezierTo(foot.dx - 5, g - h * .3, c.dx - 6, c.dy + h * .12),
        bark..strokeWidth = 6.5,
      )
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 2, g - h * .26)
          ..quadraticBezierTo(foot.dx - 14, g - h * .42, foot.dx - 17, c.dy + h * .1),
        bark..strokeWidth = 3.4,
      );
    final d = Dice(31);
    final r = math.min(h * .15, 24.0);
    void leaves(Color color, double dx, double dy, int n) {
      _p.color = tone.on(color);
      for (var i = 0; i < n; i++) {
        final a = d.unit() * 2 * math.pi, k = math.sqrt(d.unit());
        final o = c + Offset(dx + math.cos(a) * k * r * 1.55, dy + math.sin(a) * k * r * 1.7);
        canvas.drawOval(
          Rect.fromCenter(
            center: o,
            width: r * (.9 + d.unit() * .5),
            height: r * (.7 + d.unit() * .4),
          ),
          _p,
        );
      }
    }

    leaves(const Color(0xFF2B6A4A), 2, 7, 9);
    leaves(const Color(0xFF3C8557), -1, 0, 9);
    leaves(const Color(0xFF57A067), -4, -7, 6);
    final bloom = _bloom;
    if (bloom > .02) {
      for (var i = 0; i < 26; i++) {
        final a = d.unit() * 2 * math.pi, k = math.sqrt(d.unit());
        if (i / 26 > bloom) continue;
        _one(
          canvas,
          c + Offset(-2 + math.cos(a) * k * r * 1.8, math.sin(a) * k * r * 1.95),
          3.1 + d.unit() * 1.1,
          a,
          1,
        );
      }
    }
  }

  void _one(Canvas canvas, Offset at, double r, double turn, double alpha) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..scale(r)
      ..drawPath(
        _flower,
        _p..color = tone.on(const Color(0xFFFFF7EC), .38).withValues(alpha: alpha),
      )
      ..drawCircle(
        Offset.zero,
        .34,
        _p..color = tone.on(const Color(0xFFFF7E2E), .4).withValues(alpha: alpha),
      )
      ..restore();
  }

  /// The flowers that lie under the tree, more of them in the morning.
  void _fallen(Canvas canvas, Size size) {
    final d = Dice(77);
    final n = hour < 11 && hour > 4 ? 22 : 11;
    for (var i = 0; i < n; i++) {
      final k = d.unit() * d.unit();
      final at = Offset(size.width - 4 - k * size.width * .42, layout.ground + 7 + d.unit() * 15);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(1, .55);
      _one(canvas, Offset.zero, 2.7, i * 1.3, .95);
      canvas.restore();
    }
  }

  void _falling(Canvas canvas, Size size, double t) {
    final d = Dice(5);
    final c = _crown(0);
    final n = (3 + 5 * _bloom).round();
    for (var i = 0; i < n; i++) {
      final fall = 6.5 + d.unit() * 5, k = (t / fall + d.unit()) % 1;
      final from = c + Offset(-6 - d.unit() * 30, 12 + d.unit() * 20);
      final to = layout.ground + 6 + d.unit() * 14;
      final drift = 24 + d.unit() * 78;
      final at = Offset(
        from.dx - drift * k + math.sin(k * 8 + i) * 7,
        from.dy + (to - from.dy) * k,
      );
      _one(
        canvas,
        at,
        3.4,
        t * (1.1 + d.unit()) + i,
        k < .06 ? k / .06 : (k > .93 ? (1 - k) / .07 : 1),
      );
    }
  }

  void _lamp(Canvas canvas, double t) {
    final k = ((tone.night - .15) / .5).clamp(0.0, 1.0);
    final l = layout;
    final top = l.slab(1) - l.storey * .1 - math.min(l.windowTall, 60) - 2;
    final at = Offset(l.stairs.center.dx, top - 2.4);
    if (k > 0) {
      canvas.drawCircle(
        at,
        34,
        Paint()
          ..shader = ui.Gradient.radial(at, 34, [
            HouseColor.lamp.withValues(alpha: .6 * k),
            HouseColor.lamp.withValues(alpha: 0),
          ]),
      );
    }
    canvas.drawCircle(
      at,
      2.7,
      _p..color = Color.lerp(tone.on(HouseColor.cream), const Color(0xFFFFF3C9), k)!,
    );
    if (k < .5) return;
    for (var i = 0; i < 3; i++) {
      final a = t * (2.1 + i * .6) + i * 2.2;
      canvas.drawCircle(
        at + Offset(math.cos(a) * (9 + i * 3), math.sin(a * 1.4) * (6 + i * 2)),
        .95,
        _p..color = const Color(0xFFFFF4D8).withValues(alpha: .85),
      );
    }
  }

  @override
  bool shouldRepaint(LifePainter old) =>
      old.layout != layout || old.tone != tone || old.hour != hour;
}
