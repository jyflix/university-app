import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'shelf_layout.dart';

/// Everything about the bookcase that changes from frame to frame. The
/// [LibraryShelf] sets the values and calls [tell], and the painters draw them.
class ShelfMotion extends ChangeNotifier {
  /// How far the case is scrolled, in pixels.
  double offset = 0;

  /// How far all books lean at the moment, in radians, because the case was
  /// scrolled.
  double sway = 0;

  /// Index of the spine that is held, and how far it is pulled down, in pixels.
  int? held;
  double pull = 0;

  /// Index of the spine whose book is open. Its place on the shelf is empty.
  int? away;

  /// Ids of the books that match the search, and how far they have come forward,
  /// 0 to 1.
  Set<String> found = const {};
  double search = 0;

  /// Makes the painters draw the new values.
  void tell() => notifyListeners();

  /// Where the held book is now, given its [box] on the screen.
  Rect lifted(Rect box) {
    final s = 1 + math.min(pull / 420, .2);
    return Rect.fromCenter(
      center: box.center + Offset(0, pull - box.height * (s - 1) / 2 + math.min(pull, 30) * .2),
      width: box.width * s,
      height: box.height * s,
    );
  }

  /// How far the held book still leans. It hangs straight once it is out.
  double leaning(Spine s) => s.lean * (1 - (pull / 40).clamp(0, 1));
}

/// The heights in the picture of the bookcase, in pixels from its top, worked
/// out from the [height] of the picture.
class ShelfFrame {
  ShelfFrame(this.height);
  final double height;

  /// The board on which the books stand.
  double get floor => height - 54;

  /// The lower edge of the beam with the lamps, above the books.
  double get beam => height * reach;

  /// The clear height between the two.
  double get tall => floor - beam;

  /// Height of the front of the board, where the name plates are.
  static const front = 27.0;

  /// Where the beam is, as a share of the height. The shelves above it are out
  /// of reach.
  static const reach = .47;
}

/// Draws the bookcase: the shelf with the books, the dark shelves above it, a
/// window at the left end, lamps on the beam and a ladder.
class ShelfPainter extends CustomPainter {
  ShelfPainter(this.layout, this.motion, this.light) : super(repaint: motion);

  /// Where everything stands.
  final ShelfLayout layout;

  /// How far the case is scrolled, and which books lean, hang or come forward.
  final ShelfMotion motion;

  /// Colours of the room, how bright the lamps are, and the sky in the window.
  final LibraryLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final f = ShelfFrame(size.height);
    final p = Paint();
    final from = motion.offset - 60, to = motion.offset + size.width + 60;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, p..color = light.wall)
      ..translate(-motion.offset, 0);
    const start = ShelfLayout.window;
    final end = layout.width - 26;
    _upper(canvas, f, from, to);
    // The case: back board, books, then the wood in front.
    canvas.drawRect(Rect.fromLTRB(start, f.beam, end, f.floor), p..color = light.hollow);
    canvas.drawRect(
      Rect.fromLTRB(start, f.beam, end, f.beam + 20),
      p..color = const Color(0xFF1A0E14).withValues(alpha: .34),
    );
    _lamplight(canvas, f, from, to);
    for (final (kind, x) in layout.props) {
      if (x > from && x < to) _prop(canvas, kind, Offset(x, f.floor));
    }
    for (final (i, s) in layout.spines.indexed) {
      if (s.box.right < from || s.box.left > to || i == motion.away || i == motion.held) continue;
      _stand(canvas, s, f);
    }
    _lamplight(canvas, f, from, to, over: true);
    _wood(canvas, f, from, to, end);
    _window(canvas, f);
    canvas.restore();
    // The held book is drawn last and is not clipped, because it may hang down
    // over the page below.
    if (motion.held case final i?) {
      final s = layout.spines[i];
      final box = motion.lifted(s.box.translate(-motion.offset, f.beam));
      canvas.drawRRect(
        RRect.fromRectAndRadius(box.translate(5, 9).inflate(1), const Radius.circular(5)),
        Paint()
          ..color = const Color(0xFF120A14).withValues(alpha: .4 * (motion.pull / 40).clamp(0, 1))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas
        ..save()
        ..translate(box.left, box.bottom)
        ..rotate(-motion.leaning(s))
        ..scale(box.width / s.box.width)
        ..translate(0, -s.box.height);
      s.isCard ? _card(canvas, s) : s.art!.paint(canvas);
      canvas.restore();
    }
  }

  /// One spine or card on the shelf.
  void _stand(Canvas canvas, Spine s, ShelfFrame f) {
    final hit = motion.found.contains(s.book.id);
    final forward = motion.search * (hit ? 1 : 0);
    // A book rests on the corner it leans over.
    final a = -s.lean + motion.sway * (s.lean > 0 ? .35 : 1);
    canvas
      ..save()
      ..translate(a > 0 ? s.box.right : s.box.left, f.floor + 7 * forward)
      ..rotate(a)
      ..translate(a > 0 ? -s.box.width : 0, 0);
    if (forward > 0) {
      canvas
        ..translate(s.box.width / 2, 0)
        ..scale(1 + .07 * forward)
        ..translate(-s.box.width / 2, 0);
    }
    canvas.translate(0, -s.box.height);
    s.isCard ? _card(canvas, s) : s.art!.paint(canvas);
    if (motion.search > 0 && !hit) {
      canvas.drawRect(
        Rect.fromLTWH(-1, -1, s.box.width + 2, s.box.height + 1),
        Paint()..color = light.hollow.withValues(alpha: .74 * motion.search),
      );
    }
    canvas.restore();
  }

  /// The mint card in the gap of a book, with the date on which it comes back.
  void _card(Canvas canvas, Spine s) {
    final r = Offset.zero & s.box.size;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2.5)),
        Paint()..color = light.on(Paper.mint.day),
      )
      ..drawRect(
        Rect.fromLTWH(0, r.height - 7, r.width, 7),
        Paint()..color = light.on(const Color(0xFF8CCBA8)),
      )
      ..save()
      ..translate(r.width / 2 - 7.5, r.height - 14)
      ..rotate(-math.pi / 2);
    s.words!.paint(canvas, Offset.zero);
    canvas.restore();
  }

  /// The dark shelves above the beam. The headline lies over them, so they show
  /// only shapes and no detail.
  void _upper(Canvas canvas, ShelfFrame f, double from, double to) {
    final p = Paint();
    const start = ShelfLayout.window;
    final end = layout.width - 26;
    canvas.drawRect(Rect.fromLTRB(start, 0, end, f.beam), p..color = light.wallDeep);
    const row = 88.0;
    final top = f.beam - 14;
    final tones = [
      for (var i = 0; i < 4; i++) Color.lerp(light.wallDeep, light.wall, .35 + i * .4)!,
    ];
    for (final q in layout.quiet) {
      if (q.x + q.width < from || q.x > to) continue;
      final tall = (row - 12) * q.tall;
      canvas.drawRect(
        Rect.fromLTWH(q.x, top - q.row * row - 8 - tall, q.width, tall),
        p..color = tones[q.tone],
      );
    }
    p.color = Color.lerp(light.wallDeep, light.wood, .3)!;
    for (var i = 1; i < 4; i++) {
      canvas.drawRect(Rect.fromLTRB(start, top - i * row - 8, end, top - i * row), p);
    }
    for (final (_, x, _) in layout.sections) {
      canvas.drawRect(Rect.fromLTWH(x - ShelfLayout.upright, 0, ShelfLayout.upright, f.beam), p);
    }
  }

  /// Everything in front of the books: the beam, the boards between sections,
  /// the shelf with its name plates, the lamps and the ladder.
  void _wood(Canvas canvas, ShelfFrame f, double from, double to, double end) {
    final p = Paint();
    const start = ShelfLayout.window;
    // The beam over the shelf.
    canvas
      ..drawRect(Rect.fromLTRB(start - 5, f.beam - 15, end + 5, f.beam), p..color = light.wood)
      ..drawRect(
        Rect.fromLTRB(start - 5, f.beam - 15, end + 5, f.beam - 11),
        p..color = light.woodLight,
      )
      ..drawRect(Rect.fromLTRB(start - 1, f.beam, end + 1, f.beam + 3), p..color = light.woodDark);
    for (final x in [
      for (final s in layout.sections) s.$2 - ShelfLayout.upright,
      end - ShelfLayout.upright,
    ]) {
      canvas
        ..drawRect(Rect.fromLTWH(x, f.beam, ShelfLayout.upright, f.tall), p..color = light.wood)
        ..drawRect(Rect.fromLTWH(x, f.beam, 3, f.tall), p..color = light.woodLight)
        ..drawRect(
          Rect.fromLTWH(x + ShelfLayout.upright - 3, f.beam, 3, f.tall),
          p..color = light.woodDark,
        );
    }
    // The shelf, its front, and the cupboards under it.
    canvas
      ..drawRect(Rect.fromLTRB(start, f.floor, end, f.height), p..color = light.wood)
      ..drawRect(
        Rect.fromLTRB(start - 5, f.floor, end + 5, f.floor + 4),
        p..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(start, f.floor + ShelfFrame.front + 6, end, f.floor + ShelfFrame.front + 10),
        p..color = light.woodDark,
      )
      ..drawRect(
        Rect.fromLTRB(start, f.floor + ShelfFrame.front + 10, end, f.height),
        p..color = Color.lerp(light.wood, light.woodDark, .45)!,
      );
    for (final (i, (_, a, b)) in layout.sections.indexed) {
      if (b < from || a > to) continue;
      final text = layout.plates[i];
      final plate = Rect.fromLTWH(
        (a + 10).clamp(
          math.min(from + 80, b - text.width - 34),
          math.max(b - text.width - 34, a + 10),
        ),
        f.floor + 9,
        text.width + 20,
        20,
      );
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(plate.inflate(1.8), const Radius.circular(5)),
          p..color = light.brass,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(plate, const Radius.circular(3.5)),
          p..color = light.cream,
        );
      text.paint(canvas, Offset(plate.left + 10, plate.center.dy - text.height / 2 + .5));
    }
    for (final x in _lamps(from, to)) {
      canvas
        ..drawRect(Rect.fromLTWH(x - 1.6, f.beam - 24, 3.2, 14), p..color = light.brass)
        ..drawPath(
          Path()
            ..moveTo(x - 22, f.beam - 4)
            ..quadraticBezierTo(x - 18, f.beam - 19, x, f.beam - 19)
            ..quadraticBezierTo(x + 18, f.beam - 19, x + 22, f.beam - 4)
            ..close(),
          p..color = light.brass,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 18, f.beam - 4, 36, 3.4),
            const Radius.circular(2),
          ),
          p..color = Color.lerp(light.woodDark, const Color(0xFFFFF0C2), light.lamps)!,
        );
    }
    if (layout.sections.length > 1) _ladder(canvas, f, layout.sections[1].$2 - 8);
  }

  void _ladder(Canvas canvas, ShelfFrame f, double x) {
    final foot = Offset(x - 26, f.height - 4), top = Offset(x + 5, f.beam - 24);
    final rail = Paint()
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round
      ..color = light.woodLight;
    final shade = Paint()
      ..strokeWidth = 2.2
      ..color = light.woodDark;
    const across = Offset(35, 0);
    canvas.drawRect(
      Rect.fromLTRB(ShelfLayout.window, f.beam - 10, layout.width - 26, f.beam - 6),
      Paint()..color = light.brass,
    );
    for (var i = 1; i < 8; i++) {
      final a = Offset.lerp(foot, top, i / 8)!;
      canvas
        ..drawLine(a, a + across, rail..strokeWidth = 5)
        ..drawLine(
          a + const Offset(0, 2.6),
          a + across + const Offset(0, 2.6),
          shade..strokeWidth = 1.6,
        );
    }
    for (final o in [Offset.zero, across]) {
      canvas
        ..drawLine(foot + o, top + o, rail..strokeWidth = 6.5)
        ..drawLine(
          foot + o + const Offset(2.4, 0),
          top + o + const Offset(2.4, 0),
          shade..strokeWidth = 1.8,
        );
    }
  }

  /// Where the brass lamps hang on the beam, those near the screen only.
  Iterable<double> _lamps(double from, double to) sync* {
    for (var x = ShelfLayout.window + 110; x < layout.width - 60; x += 210) {
      if (x > from - 80 && x < to + 80) yield x;
    }
  }

  /// The cones of light under the lamps. They are drawn on the back of the case,
  /// and once more, fainter, [over] the books.
  void _lamplight(Canvas canvas, ShelfFrame f, double from, double to, {bool over = false}) {
    if (light.lamps < .05) return;
    for (final x in _lamps(from, to)) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x - 16, f.beam),
          Offset(x + 16, f.beam),
          Offset(x + 118, f.floor),
          Offset(x - 118, f.floor),
        ], true),
        Paint()
          ..blendMode = over ? BlendMode.plus : BlendMode.srcOver
          ..shader = ui.Gradient.radial(Offset(x, f.beam + 4), f.tall * 1.1, [
            const Color(0xFFFFC46B).withValues(alpha: (over ? .15 : .75) * light.lamps),
            const Color(0x00FFC46B),
          ]),
      );
    }
  }

  /// The window at the left end, with the sky of the hour, a hill and a tree.
  void _window(Canvas canvas, ShelfFrame f) {
    final sky = light.sky;
    final box = Rect.fromLTRB(22, f.beam - 4, ShelfLayout.window - 18, f.floor - 8);
    final arch = RRect.fromRectAndCorners(
      box,
      topLeft: Radius.circular(box.width / 2),
      topRight: Radius.circular(box.width / 2),
    );
    final p = Paint();
    // The wall under and around it, with a skirting like the case beside it.
    canvas
      ..drawRect(
        Rect.fromLTRB(0, f.floor + ShelfFrame.front + 6, ShelfLayout.window, f.height),
        p..color = light.wallDeep,
      )
      ..drawRRect(arch.inflate(9), p..color = light.wood)
      ..drawRRect(arch.inflate(9).deflate(3), p..color = light.woodLight)
      ..drawRRect(arch.inflate(4), p..color = light.woodDark)
      ..save()
      ..clipRRect(arch)
      ..drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.linear(
            box.topCenter,
            box.bottomCenter,
            [sky.top, sky.middle, sky.low],
            const [0, .5, .85],
          ),
      );
    final day = light.hour > sunrise && light.hour < sunset;
    final disc = box.center + Offset(day ? 18 : -14, -box.height * .2);
    canvas
      ..drawCircle(disc, 27, p..color = const Color(0xFFFFF4E2).withValues(alpha: .22))
      ..drawCircle(disc, 15, p..color = day ? const Color(0xFFFFEDB8) : const Color(0xFFF3EEDC));
    if (!day) {
      canvas.drawCircle(
        disc + const Offset(7, -4),
        13,
        p..color = Color.lerp(sky.top, sky.middle, .4)!,
      );
    }
    canvas
      ..translate(box.left, box.top)
      ..drawPath(
        hillPath(box.size, box.height * .7, rise: 16, seed: 3),
        p..color = sky.haze(const Color(0xFF4F9271), .3),
      );
    paintGulmohar(
      canvas,
      Offset(box.width * .1, box.height * 1.02),
      box.height * .62,
      sky,
      seed: 3,
      time: Ambient.restingTime,
    );
    canvas.restore();
    final bar = Paint()
      ..color = light.cream
      ..strokeWidth = 3.4;
    final spring = box.top + box.width / 2;
    canvas
      ..drawLine(Offset(box.center.dx, box.top), Offset(box.center.dx, box.bottom), bar)
      ..drawLine(Offset(box.left, spring), Offset(box.right, spring), bar)
      ..drawLine(
        Offset(box.left, spring + (box.bottom - spring) * .5),
        Offset(box.right, spring + (box.bottom - spring) * .5),
        bar..strokeWidth = 2.4,
      )
      // The sill, deep enough for a cushion.
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(3, f.floor - 8, ShelfLayout.window - 3, f.floor + 4),
          const Radius.circular(3),
        ),
        p..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(8, f.floor + 4, ShelfLayout.window - 8, f.floor + 8),
        p..color = light.woodDark,
      );
  }

  /// One of the things between the books. The middle of its foot is at [at].
  void _prop(Canvas canvas, Prop kind, Offset at) {
    final p = Paint();
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    switch (kind) {
      case Prop.plant:
        final leaf = Paint()..color = light.on(const Color(0xFF4FA35C));
        final dark = Paint()..color = light.on(const Color(0xFF2E7A48));
        for (final (a, l, back) in const [
          (-.95, 56.0, true),
          (.9, 60.0, true),
          (-.45, 78.0, false),
          (.4, 84.0, false),
          (0.0, 70.0, true),
        ]) {
          canvas
            ..save()
            ..translate(0, -28)
            ..rotate(a)
            ..drawPath(
              Path()
                ..moveTo(0, 0)
                ..cubicTo(-15, -l * .45, -9, -l * .8, 0, -l)
                ..cubicTo(9, -l * .8, 15, -l * .45, 0, 0),
              back ? dark : leaf,
            )
            ..restore();
        }
        canvas
          ..drawPath(
            Path()..addPolygon(const [
              Offset(-17, -32),
              Offset(17, -32),
              Offset(12, 0),
              Offset(-12, 0),
            ], true),
            p..color = light.on(const Color(0xFFE07A45)),
          )
          ..drawRect(
            const Rect.fromLTWH(-19, -35, 38, 8),
            p..color = light.on(const Color(0xFFF1955F)),
          );
      case Prop.globe:
        canvas
          ..drawPath(
            Path()..addPolygon(const [
              Offset(-15, 0),
              Offset(15, 0),
              Offset(8, -7),
              Offset(-8, -7),
            ], true),
            p..color = light.woodDark,
          )
          ..drawRect(const Rect.fromLTWH(-2, -18, 4, 12), p..color = light.brass)
          ..drawArc(
            Rect.fromCircle(center: const Offset(0, -46), radius: 30),
            -1.1,
            3.1,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.5
              ..color = light.brass,
          )
          ..drawCircle(const Offset(0, -46), 26, p..color = light.on(const Color(0xFF4C9BD8)))
          ..save()
          ..clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(0, -46), radius: 26)));
        p.color = light.on(const Color(0xFF8CC57A));
        canvas
          ..drawOval(const Rect.fromLTWH(-24, -66, 26, 24), p)
          ..drawOval(const Rect.fromLTWH(-12, -48, 15, 25), p)
          ..drawOval(const Rect.fromLTWH(12, -58, 20, 30), p)
          ..restore();
      case Prop.pile:
        for (final (i, t) in const [0, 3, 6, 4].indexed) {
          final w = 52.0 - i * 4, y = -13.0 * (i + 1);
          canvas
            ..drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(-w / 2 + (i.isEven ? 2 : -2), y, w, 12),
                const Radius.circular(2),
              ),
              p..color = light.on(Hues.toneSolid(t)),
            )
            ..drawRect(
              Rect.fromLTWH(-w / 2 + 6 + (i.isEven ? 2 : -2), y, 3, 12),
              p..color = light.cream,
            );
        }
        canvas
          ..drawOval(
            const Rect.fromLTWH(-13, -70, 24, 18),
            p..color = light.on(const Color(0xFFE0483A)),
          )
          ..drawRect(const Rect.fromLTWH(-2, -74, 2.4, 6), p..color = light.woodDark);
      case Prop.bell:
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -8, 40, 8), const Radius.circular(3)),
            p..color = light.woodDark,
          )
          ..drawPath(
            Path()
              ..moveTo(-17, -8)
              ..arcToPoint(const Offset(17, -8), radius: const Radius.circular(17))
              ..close(),
            p..color = light.brass,
          )
          ..drawCircle(const Offset(0, -27), 3.4, p..color = light.cream);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShelfPainter old) => old.layout != layout || old.light != light;
}
