import 'dart:math' as math;

import '../../../../core/core.dart';

/// The size every poster is drawn at. It is scaled to fit wherever it hangs.
const posterSize = Size(300, 400);

/// What a poster shows, picked from what the event is about.
enum Motif {
  raga(Color(0xFF2B1D5E), Color(0xFFFFF1DC), Color(0xFFFFB43A), Rect.fromLTRB(20, 24, 280, 178)),
  kites(Color(0xFFFFC42E), Color(0xFF33182A), Color(0xFFDB3515), Rect.fromLTRB(20, 196, 262, 342)),
  build(Color(0xFF0E4A45), Color(0xFFE9FFF3), Color(0xFF7FE3B4), Rect.fromLTRB(20, 196, 280, 336)),
  cricket(Color(0xFFE2431D), Color(0xFFFFF1DC), Color(0xFFFFD36B), Rect.fromLTRB(20, 22, 270, 176)),
  lecture(Color(0xFFF6EBD8), Color(0xFF241C30), Color(0xFF2F6FE0), Rect.fromLTRB(20, 24, 276, 170)),
  stage(Color(0xFF4F1141), Color(0xFFFFE9F2), Color(0xFFFF8FB8), Rect.fromLTRB(20, 212, 210, 342)),
  bloom(Color(0xFF13506B), Color(0xFFFFF4E2), Color(0xFFFFC42E), Rect.fromLTRB(20, 24, 270, 190));

  const Motif(this.ground, this.ink, this.accent, this.title);
  final Color ground;
  final Color ink;
  final Color accent;

  /// Where the title goes, so it never lies on the picture.
  final Rect title;

  /// Picks the picture by words in the title, the description and the host.
  static Motif of(CampusEvent e) {
    final words = '${e.title} ${e.about} ${e.host}'.toLowerCase();
    bool says(List<String> any) => any.any(words.contains);
    if (says(const ['raga', 'music', 'concert', 'sitar', 'song'])) return raga;
    if (says(const ['kite'])) return kites;
    if (says(const ['cricket', 'match', 'football', 'overs', 'sports'])) return cricket;
    if (says(const ['mic', 'poem', 'stand-up', 'theatre', 'film', 'play'])) return stage;
    if (says(const ['hack', 'workshop', 'build', 'lab'])) return build;
    if (says(const ['lecture', 'talk', 'seminar', 'compiler'])) return lecture;
    return bloom;
  }
}

/// Paints the picture on a poster. [shift] slides its layers against each other
/// while the poster is tilted, from -1 to 1.
class PosterArt extends CustomPainter {
  PosterArt(this.motif, this.time, {this.shift = 0}) : super(repaint: time);
  final Motif motif;
  final ValueNotifier<double> time;
  final double shift;

  static const _cream = Color(0xFFFFF1DC);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = motif.ground);
    final t = time.value;
    switch (motif) {
      case Motif.raga:
        _raga(canvas, t);
      case Motif.kites:
        _kites(canvas, t);
      case Motif.build:
        _build(canvas, t);
      case Motif.cricket:
        _cricket(canvas, t);
      case Motif.lecture:
        _lecture(canvas, t);
      case Motif.stage:
        _stage(canvas, t);
      case Motif.bloom:
        _bloom(canvas, t);
    }
    canvas.restore();
  }

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A sitar in the rain, in front of a low red sun.
  void _raga(Canvas c, double t) {
    c.drawCircle(Offset(206 + shift * 16, 274), 96, _fill(const Color(0xFFE2432A)));
    for (var i = 0; i < 4; i++) {
      final y = 262.0 + i * 27;
      c.drawRect(Rect.fromLTWH(100 + shift * 16, y, 210, 3.0 + i * 3), _fill(motif.ground));
    }
    final d = Dice(5);
    final rain = _line(const Color(0xFF8C7BE0), 1.7);
    for (var i = 0; i < 46; i++) {
      final fast = 90 + d.unit() * 70;
      final x = d.unit() * 380 - 20, y = (d.unit() * 460 + t * fast) % 460 - 40;
      final long = 12 + d.unit() * 16;
      c.drawLine(Offset(x, y), Offset(x - long * .26, y + long), rain);
    }
    c
      ..save()
      ..translate(80 - shift * 12, 274)
      ..rotate(1.05)
      ..scale(.87);
    // Neck, frets, pegs.
    c
      ..drawRRect(
        RRect.fromLTRBR(-13, -286, 13, 0, const Radius.circular(8)),
        _fill(const Color(0xFF8A3B1E)),
      )
      ..drawRRect(
        RRect.fromLTRBR(-8, -280, 8, 0, const Radius.circular(5)),
        _fill(const Color(0xFFE98B45)),
      );
    for (var i = 0; i < 13; i++) {
      final y = -252.0 + i * 17;
      c.drawPath(
        Path()
          ..moveTo(-15, y)
          ..quadraticBezierTo(0, y - 6, 15, y),
        _line(motif.accent, 2.6),
      );
    }
    for (var i = 0; i < 5; i++) {
      final left = i.isEven;
      c
        ..drawLine(
          Offset(left ? -13 : 13, -272.0 + i * 17),
          Offset(left ? -29 : 29, -276.0 + i * 17),
          _line(_cream, 4),
        )
        ..drawCircle(Offset(left ? -31 : 31, -276.5 + i * 17), 4.6, _fill(motif.accent));
    }
    // The gourd.
    final gourd = Path()
      ..moveTo(-13, -30)
      ..cubicTo(-24, 0, -66, 4, -66, 52)
      ..cubicTo(-66, 92, -34, 116, 0, 116)
      ..cubicTo(34, 116, 66, 92, 66, 52)
      ..cubicTo(66, 4, 24, 0, 13, -30)
      ..close();
    c
      ..drawPath(gourd, _fill(const Color(0xFFB9502A)))
      ..drawOval(const Rect.fromLTRB(-52, 6, 52, 104), _fill(const Color(0xFFE98B45)))
      ..drawOval(const Rect.fromLTRB(-40, 14, 28, 62), _fill(const Color(0xFFF4A65E)))
      ..drawRRect(RRect.fromLTRBR(-25, 60, 25, 70, const Radius.circular(3)), _fill(_cream));
    for (var i = 0; i < 9; i++) {
      final a = math.pi * 2 * i / 9;
      c.drawCircle(
        Offset(math.cos(a) * 45, 55 + math.sin(a) * 42),
        2.4,
        _fill(const Color(0xFF8A3B1E)),
      );
    }
    for (var i = -2; i <= 2; i++) {
      final hum = math.sin(t * 9 + i * 1.8) * .8;
      c.drawPath(
        Path()
          ..moveTo(i * 2.6, -276)
          ..quadraticBezierTo(i * 3.2 + hum, -100, i * 6, 65),
        _line(_cream, 1.1),
      );
    }
    c.restore();
  }

  void _kites(Canvas c, double t) {
    c
      ..drawCircle(Offset(262 + shift * 8, 56), 36, _fill(const Color(0xFFFFE08A)))
      ..drawPath(_cloudBand(166 + shift * 6, 26), _fill(const Color(0xFFFFD968)));
    _kite(
      c,
      Offset(76 + shift * 24, 72),
      32,
      -.4 + math.sin(t * 1.1) * .08,
      const Color(0xFF1E9E86),
      const Color(0xFF127A67),
      t + 2,
    );
    _kite(
      c,
      Offset(184 - shift * 18, 104 + math.sin(t * .9) * 4),
      84,
      .28 + math.sin(t * .8) * .05,
      const Color(0xFFDB3515),
      const Color(0xFFA91F6B),
      t,
    );
  }

  Path _cloudBand(double y, double r) {
    final p = Path()..moveTo(-30, y + 200);
    for (var i = -1; i < 7; i++) {
      p.addOval(
        Rect.fromCircle(
          center: Offset(i * 56.0, y + (i.isEven ? 0 : 12)),
          radius: r + (i % 3) * 10,
        ),
      );
    }
    return p..addRect(Rect.fromLTRB(-30, y + 6, 340, 420));
  }

  void _kite(Canvas c, Offset at, double r, double turn, Color a, Color b, double t) {
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn);
    final top = Offset(0, -r),
        right = Offset(r * .86, 0),
        low = Offset(0, r),
        left = Offset(-r * .86, 0);
    // The line runs off the poster, the tail follows the wind.
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(r * .7, r * 1.3, r * 2.3, r * 1.6),
      _line(motif.ink, 1.4),
    );
    c
      ..drawPath(Path()..addPolygon([top, right, Offset.zero], true), _fill(b))
      ..drawPath(Path()..addPolygon([right, low, Offset.zero], true), _fill(a))
      ..drawPath(Path()..addPolygon([low, left, Offset.zero], true), _fill(b))
      ..drawPath(Path()..addPolygon([left, top, Offset.zero], true), _fill(a))
      ..drawCircle(Offset(0, -r * .34), r * .16, _fill(_cream))
      ..drawLine(top, low, _line(motif.ink, r * .028))
      ..drawPath(
        Path()
          ..moveTo(left.dx, left.dy)
          ..quadraticBezierTo(0, -r * .46, right.dx, right.dy),
        _line(motif.ink, r * .028),
      )
      ..drawPath(
        Path()
          ..addPolygon([low, low + Offset(-r * .2, r * .24), low + Offset(r * .2, r * .24)], true),
        _fill(_cream),
      );
    var o = low + Offset(0, r * .2);
    for (var i = 0; i < 4; i++) {
      final next = o + Offset(math.sin(t * 2 + i * .9) * r * .1, r * .14);
      c
        ..drawLine(o, next, _line(motif.ink, 1.3))
        ..drawPath(
          Path()..addPolygon([
            next,
            next + Offset(-r * .1, -r * .06),
            next + Offset(-r * .1, r * .06),
          ], true),
          _fill(i.isEven ? a : _cream),
        )
        ..drawPath(
          Path()..addPolygon([
            next,
            next + Offset(r * .1, -r * .06),
            next + Offset(r * .1, r * .06),
          ], true),
          _fill(i.isEven ? a : _cream),
        );
      o = next;
    }
    c.restore();
  }

  /// A spanner between two brackets, on graph paper.
  void _build(Canvas c, double t) {
    final grid = _line(const Color(0xFF17625A), 1);
    for (var x = 0.0; x <= 300; x += 20) {
      c.drawLine(Offset(x, 0), Offset(x, 400), grid);
    }
    for (var y = 0.0; y <= 400; y += 20) {
      c.drawLine(Offset(0, y), Offset(300, y), grid);
    }
    final o = Offset(150 + shift * 14, 104);
    final bracket = _line(motif.accent, 17);
    for (final s in const [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(o.dx + s * 72, 48)
          ..lineTo(o.dx + s * 116, 104)
          ..lineTo(o.dx + s * 72, 160),
        bracket,
      );
    }
    c
      ..save()
      ..translate(o.dx - shift * 24, o.dy)
      ..rotate(.62 + math.sin(t * .9) * .1);
    final jaw = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(0, -56), radius: 32)),
      Path()..addPolygon(const [
        Offset(-13, -100),
        Offset(13, -100),
        Offset(13, -58),
        Offset(0, -48),
        Offset(-13, -58),
      ], true),
    );
    final ring = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(0, 62), radius: 25)),
      Path()..addPolygon([
        for (var i = 0; i < 6; i++) const Offset(0, 62) + Offset.fromDirection(i * math.pi / 3, 12),
      ], true),
    );
    c
      ..drawRRect(
        RRect.fromLTRBR(-13, -40, 13, 50, const Radius.circular(4)),
        _fill(const Color(0xFFFFC42E)),
      )
      ..drawRRect(
        RRect.fromLTRBR(1, -28, 6, 38, const Radius.circular(3)),
        _fill(const Color(0xFFE29A12)),
      )
      ..drawPath(jaw, _fill(const Color(0xFFFFC42E)))
      ..drawPath(ring, _fill(const Color(0xFFFFC42E)))
      ..restore();
  }

  /// The ball has just gone through the stumps.
  void _cricket(Canvas c, double t) {
    final band = _fill(const Color(0xFFF2602F));
    for (final (x, w) in const [(-60.0, 60.0), (70.0, 60.0), (200.0, 60.0)]) {
      c.drawPath(
        Path()..addPolygon([
          Offset(x + shift * 10, 400),
          Offset(x + w + shift * 10, 400),
          Offset(x + w + 190, 0),
          Offset(x + 190, 0),
        ], true),
        band,
      );
    }
    c.drawRect(const Rect.fromLTRB(0, 356, 300, 400), _fill(const Color(0xFF1F7A4C)));
    void stump(double x, double lean, double lift) {
      c
        ..save()
        ..translate(x - shift * 12, 360 - lift)
        ..rotate(lean)
        ..drawRRect(RRect.fromLTRBR(-7, -146, 7, 0, const Radius.circular(6)), _fill(_cream))
        ..drawRRect(
          RRect.fromLTRBR(1.5, -142, 7, 0, const Radius.circular(4)),
          _fill(const Color(0xFFE8CFA6)),
        )
        ..drawRect(const Rect.fromLTRB(-7, -118, 7, -110), _fill(const Color(0xFF2448C8)))
        ..restore();
    }

    stump(66, -.2, 6);
    stump(108, -.03, 0);
    stump(150, .16, 10);
    for (final (o, a) in const [(Offset(58, 190), -.8), (Offset(136, 172), .55)]) {
      c
        ..save()
        ..translate(o.dx - shift * 20, o.dy + math.sin(t * 1.4 + a) * 4)
        ..rotate(a + math.sin(t * .8) * .1)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 38, height: 8),
            const Radius.circular(4),
          ),
          _fill(motif.accent),
        )
        ..restore();
    }
    final ball = Offset(222 + shift * 26, 262);
    for (var i = 1; i < 5; i++) {
      c.drawLine(
        ball + Offset(34.0 + i * 5, -26.0 + i * 11),
        ball + Offset(72.0 + i * 9, -18.0 + i * 13),
        _line(_cream.withValues(alpha: .7), 4),
      );
    }
    c
      ..drawCircle(ball, 46, _fill(const Color(0xFF8E1410)))
      ..drawCircle(ball + const Offset(-6, -7), 36, _fill(const Color(0xFFB3201A)))
      ..save()
      ..translate(ball.dx, ball.dy)
      ..rotate(.5 + t * .3);
    for (final x in const [-6.0, 6.0]) {
      c.drawLine(Offset(x, -44), Offset(x, 44), _line(_cream, 1.8));
    }
    for (var y = -36.0; y <= 36; y += 9) {
      c.drawLine(Offset(-11, y), Offset(11, y), _line(_cream, 1.8));
    }
    c.restore();
  }

  /// A sentence taken apart into a tree.
  void _lecture(Canvas c, double t) {
    const nodes = [
      (Offset(150, 206), 25.0, 0),
      (Offset(82, 268), 20.0, 1),
      (Offset(214, 268), 20.0, 2),
      (Offset(40, 330), 15.0, 3),
      (Offset(118, 330), 15.0, 0),
      (Offset(188, 330), 15.0, 1),
      (Offset(256, 330), 15.0, 3),
    ];
    const tints = [Color(0xFF2F6FE0), Color(0xFFDB3515), Color(0xFF1E9E86), Color(0xFFF2B21E)];
    Offset at(int i) => nodes[i].$1 + Offset(shift * (8 + i * 2.0), math.sin(t * .8 + i) * 2.4);
    for (final (a, b) in const [(0, 1), (0, 2), (1, 3), (1, 4), (2, 5), (2, 6)]) {
      c.drawLine(at(a), at(b), _line(motif.ink, 4));
    }
    // One branch is being read right now.
    final step = (t * .7) % 6;
    for (final (i, n) in nodes.indexed) {
      final o = at(i), r = n.$2;
      final tint = _fill(tints[n.$3]);
      switch (i % 3) {
        case 0:
          c.drawCircle(o, r, tint);
        case 1:
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCircle(center: o, radius: r * .92),
              Radius.circular(r * .3),
            ),
            tint,
          );
        default:
          c.drawPath(
            Path()..addPolygon([
              o + Offset(0, -r * 1.14),
              o + Offset(r * 1.14, 0),
              o + Offset(0, r * 1.14),
              o + Offset(-r * 1.14, 0),
            ], true),
            tint,
          );
      }
      if ((step - i).abs() < .5) c.drawCircle(o, r + 7, _line(motif.ink, 3));
      c.drawCircle(o, r * .26, _fill(_cream));
    }
  }

  /// One microphone, one light.
  void _stage(Canvas c, double t) {
    final sway = math.sin(t * .6) * 14 + shift * 26;
    c
      ..drawPath(
        Path()..addPolygon([
          const Offset(258, -20),
          const Offset(292, -20),
          Offset(306 + sway, 384),
          Offset(116 + sway, 384),
        ], true),
        _fill(const Color(0xFF7D1F5F)),
      )
      ..drawPath(
        Path()..addPolygon([
          const Offset(264, -20),
          const Offset(286, -20),
          Offset(276 + sway * .7, 384),
          Offset(158 + sway * .7, 384),
        ], true),
        _fill(const Color(0xFFA32F72)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(212 + sway * .8, 382), width: 190, height: 34),
        _fill(const Color(0xFFD9578F)),
      );
    c
      ..drawLine(const Offset(222, 380), const Offset(222, 236), _line(const Color(0xFF1C0B1B), 9))
      ..drawLine(const Offset(186, 382), const Offset(258, 382), _line(const Color(0xFF1C0B1B), 10))
      ..save()
      ..translate(208 - shift * 12, 176)
      ..rotate(-.42);
    c
      ..drawPath(
        Path()..addPolygon(const [
          Offset(-21, 24),
          Offset(21, 24),
          Offset(12, 104),
          Offset(-12, 104),
        ], true),
        _fill(const Color(0xFF1C0B1B)),
      )
      ..drawRRect(RRect.fromLTRBR(-5, 44, 5, 62, const Radius.circular(5)), _fill(motif.accent));
    final head = Path()..addRRect(RRect.fromLTRBR(-46, -74, 46, 30, const Radius.circular(46)));
    c
      ..drawPath(head, _fill(const Color(0xFFFFD0E1)))
      ..save()
      ..clipPath(head)
      ..drawOval(const Rect.fromLTRB(4, -80, 80, 40), _fill(const Color(0xFFF2A3C3)));
    for (var i = -7; i < 8; i++) {
      c
        ..drawLine(
          Offset(i * 13.0 - 60, -80),
          Offset(i * 13.0 + 60, 36),
          _line(const Color(0xFFB4517F), 2),
        )
        ..drawLine(
          Offset(i * 13.0 + 60, -80),
          Offset(i * 13.0 - 60, 36),
          _line(const Color(0xFFB4517F), 2),
        );
    }
    c
      ..restore()
      ..drawRRect(RRect.fromLTRBR(-48, 14, 48, 30, const Radius.circular(8)), _fill(motif.accent))
      ..restore();
  }

  /// For everything else: the university's own flower, very large.
  void _bloom(Canvas c, double t) {
    c
      ..drawCircle(Offset(214 + shift * 10, 306), 150, _fill(const Color(0xFF1B6A8B)))
      ..save()
      ..translate(214 - shift * 14, 306)
      ..rotate(math.sin(t * .3) * .08);
    paintBlossom(c, 128, Flowers.gulmohar);
    c.restore();
  }

  @override
  bool shouldRepaint(PosterArt old) => old.motif != motif || old.shift != shift;
}
