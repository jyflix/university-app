import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'desk_plan.dart';
import 'hall_case.dart';
import 'peepal.dart';

/// The hall behind the desk: walls of books, the big window, and the people who
/// are in the reading room. What moves by itself is in `HallLifePainter`.
class HallPainter extends CustomPainter {
  HallPainter(this.plan, this.shelf, this.light, this.readers);
  final DeskPlan plan;
  final HallCase shelf;
  final LibraryLight light;
  final List<Person> readers;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, p..color = light.wall)
      ..translate(0, plan.top)
      ..scale(plan.u);
    final w = plan.window;
    _shade(canvas, Rect.fromLTRB(-4, -plan.above, w.left - 12, 0), 3);
    _shade(canvas, Rect.fromLTRB(w.right + 12, -plan.above, plan.w + 4, 0), 8);
    _filled(canvas, Rect.fromLTRB(-4, 0, w.left - 12, DeskPlan.counter));
    _case(canvas, Rect.fromLTRB(plan.caseFrom, 0, plan.w + 4, DeskPlan.counter));
    for (final s in shelf.slots) {
      _slot(canvas, s);
    }
    _ladder(canvas, w.left - 46);
    _window(canvas);
    _readers(canvas);
  }

  /// The dim upper shelves, behind the headline.
  void _shade(Canvas canvas, Rect r, int seed) {
    final p = Paint()..color = light.wallDeep;
    canvas.drawRect(r, p);
    final tones = [
      for (var i = 0; i < 4; i++) Color.lerp(light.wallDeep, light.wall, .3 + i * .42)!,
    ];
    final d = Dice(seed);
    const pitch = 47.0;
    for (var y = r.bottom - 1; y > r.top; y -= pitch) {
      for (var x = r.left + 7; x < r.right - 8;) {
        final wide = 5.0 + d.next(8), tall = 22.0 + d.next(15);
        if (!d.chance(.09)) {
          canvas.drawRect(Rect.fromLTWH(x, y - 5 - tall, wide, tall), p..color = tones[d.next(4)]);
        }
        x += wide + .8;
      }
      canvas.drawRect(
        Rect.fromLTRB(r.left, y - 5, r.right, y),
        p..color = Color.lerp(light.wallDeep, light.wood, .24)!,
      );
    }
    for (final x in [r.left, r.right - 6]) {
      canvas.drawRect(
        Rect.fromLTRB(x, r.top, x + 6, r.bottom),
        p..color = Color.lerp(light.wallDeep, light.wood, .3)!,
      );
    }
  }

  void _case(Canvas canvas, Rect r) {
    final p = Paint()..color = light.hollow;
    canvas.drawRect(r, p);
    for (final (i, y) in DeskPlan.boards.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(r.left, i == 0 ? 0 : DeskPlan.boards[i - 1] + 6, r.width, 7),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .34),
      );
      canvas
        ..drawRect(Rect.fromLTRB(r.left, y, r.right, y + 6), p..color = light.wood)
        ..drawRect(Rect.fromLTRB(r.left, y, r.right, y + 1.8), p..color = light.woodLight);
    }
    // Cupboards under the books.
    final low = DeskPlan.boards.last + 6;
    canvas.drawRect(
      Rect.fromLTRB(r.left, low, r.right, r.bottom),
      p..color = Color.lerp(light.wood, light.woodDark, .5)!,
    );
    for (var x = r.left + 9; x < r.right - 20; x += 50) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x, low + 6, x + 44, r.bottom + 6),
            const Radius.circular(2),
          ),
          p..color = light.woodDark,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x + 2, low + 8, x + 42, r.bottom + 6),
            const Radius.circular(2),
          ),
          p..color = Color.lerp(light.wood, light.woodDark, .28)!,
        )
        ..drawCircle(Offset(x + 37, low + 24), 1.8, p..color = light.brass);
    }
    for (final x in [r.left - 1, plan.w - 5]) {
      canvas
        ..drawRect(Rect.fromLTWH(x, -4, 8, r.bottom + 4), p..color = light.wood)
        ..drawRect(Rect.fromLTWH(x, -4, 2, r.bottom + 4), p..color = light.woodLight);
    }
    canvas
      ..drawRect(Rect.fromLTRB(r.left - 4, -8, r.right, 0), p..color = light.wood)
      ..drawRect(Rect.fromLTRB(r.left - 4, -8, r.right, -5.6), p..color = light.woodLight);
  }

  /// The case on the left holds everything that is not in the catalogue.
  void _filled(Canvas canvas, Rect r) {
    if (r.width < 10) return;
    _case(canvas, r);
    final d = Dice(23);
    final p = Paint();
    for (final y in DeskPlan.boards) {
      for (var x = r.right - 8; x > r.left;) {
        final wide = 6.0 + d.next(7), tall = 26.0 + d.next(13);
        x -= wide;
        final tone = Color.lerp(light.on(Hues.toneSolid(d.next(8))), light.hollow, .5)!;
        canvas
          ..drawRect(Rect.fromLTWH(x, y - tall, wide - .6, tall), p..color = tone)
          ..drawRect(
            Rect.fromLTWH(x, y - tall + 5, wide - .6, 2),
            p..color = Color.lerp(tone, light.cream, .3)!,
          );
      }
    }
    // The end panel of the case, beside the window.
    canvas
      ..drawRect(Rect.fromLTWH(r.right - 8, -4, 8, r.bottom + 4), p..color = light.wood)
      ..drawRect(Rect.fromLTWH(r.right - 8, -4, 2, r.bottom + 4), p..color = light.woodLight);
  }

  void _slot(Canvas canvas, Slot s) {
    final p = Paint();
    final b = s.box;
    if (s.loan == null) return paintSpine(canvas, s.book, b, light);
    if (!s.late) {
      // Out, but not late: a mint card stands in for it.
      final card = Rect.fromLTRB(b.left + 1, b.bottom - b.height * .62, b.right - 1.2, b.bottom);
      canvas
        ..drawRect(card, p..color = light.on(Paper.mint.day))
        ..drawRect(
          Rect.fromLTWH(card.left, card.top + 4, card.width, 1.6),
          p..color = light.on(const Color(0xFF6FB892)),
        );
      return;
    }
    // Late: a hole between its neighbours, deeper than the back of the case,
    // and a red label on the board.
    final hole = Rect.fromLTRB(b.left, b.top - 2, b.right, b.bottom);
    canvas
      ..drawRect(
        hole,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B0B10), Color(0xFF2E1514)],
          ).createShader(hole),
      )
      ..drawPath(
        Path()
          ..moveTo(hole.left, hole.bottom)
          ..lineTo(hole.right, hole.bottom)
          ..lineTo(hole.right - 1.8, hole.bottom - 4.4)
          ..lineTo(hole.left + 1.8, hole.bottom - 4.4)
          ..close(),
        p..color = light.woodDark,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          b.left + .6,
          b.bottom + .9,
          b.right - .6,
          b.bottom + 5.4,
          const Radius.circular(1),
        ),
        p..color = light.on(const Color(0xFFD8301F)),
      )
      ..drawRect(
        Rect.fromLTRB(b.left + 2, b.bottom + 2.7, b.right - 2, b.bottom + 3.6),
        p..color = light.on(light.cream),
      );
  }

  void _ladder(Canvas canvas, double x) {
    if (x < 18) return;
    final foot = Offset(x - 20, DeskPlan.counter + 6), top = Offset(x + 8, 3);
    final rail = Paint()
      ..strokeWidth = 4.4
      ..strokeCap = StrokeCap.round
      ..color = light.woodLight;
    final step = Paint()
      ..strokeWidth = 3.4
      ..color = light.wood;
    const across = Offset(25, 0);
    canvas.drawRect(Rect.fromLTRB(-4, 2, plan.window.left - 12, 5), Paint()..color = light.brass);
    for (var i = 1; i < 7; i++) {
      final a = Offset.lerp(foot, top, i / 7)!;
      canvas.drawLine(a, a + across, step);
    }
    canvas
      ..drawLine(foot, top, rail)
      ..drawLine(foot + across, top + across, rail);
  }

  void _window(Canvas canvas) {
    final sky = light.sky;
    final box = plan.window;
    final arch = RRect.fromRectAndCorners(
      box,
      topLeft: Radius.circular(box.width / 2),
      topRight: Radius.circular(box.width / 2),
    );
    final p = Paint();
    canvas
      ..drawRect(
        Rect.fromLTRB(box.left - 12, box.bottom, box.right + 12, DeskPlan.counter),
        p..color = light.wallDeep,
      )
      ..drawRRect(arch.inflate(9), p..color = light.wood)
      ..drawRRect(arch.inflate(6.6), p..color = light.woodLight)
      ..drawRRect(arch.inflate(3), p..color = light.woodDark)
      ..save()
      ..clipRRect(arch)
      ..drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.linear(
            box.topCenter,
            box.bottomCenter,
            [sky.top, sky.middle, sky.low],
            const [0, .5, .9],
          ),
      );
    final day = light.hour > sunrise && light.hour < sunset;
    final disc = Offset(box.left + 26, box.top + 46);
    canvas
      ..drawCircle(disc, 19, p..color = const Color(0xFFFFF4E2).withValues(alpha: .22))
      ..drawCircle(disc, 11, p..color = day ? const Color(0xFFFFEDB8) : const Color(0xFFF3EEDC));
    if (!day) {
      canvas.drawCircle(
        disc + const Offset(5, -3),
        9.6,
        p..color = Color.lerp(sky.top, sky.middle, .5)!,
      );
      final d = Dice(9);
      for (var i = 0; i < 22; i++) {
        canvas.drawCircle(
          Offset(box.left + d.unit() * box.width, box.top + d.unit() * box.height * .66),
          .5 + d.unit() * .7,
          p..color = const Color(0xFFFFF4E2).withValues(alpha: .7 * sky.night),
        );
      }
    }
    canvas
      ..save()
      ..translate(box.left, box.top)
      ..drawPath(
        hillPath(box.size, box.height * .72, rise: 12, seed: 3),
        p..color = sky.haze(const Color(0xFF4F9271), .35),
      );
    paintClockTower(
      canvas,
      Offset(box.width * .2, box.height * .9),
      46,
      sky,
      hour: light.hour,
      far: .3,
    );
    canvas
      ..drawPath(
        hillPath(box.size, box.height * .84, rise: 8, seed: 6),
        p..color = sky.on(const Color(0xFF4F8F52)),
      )
      ..restore();
    paintPeepalTrunk(canvas, box, sky);
    canvas.restore();
  }

  /// The real people in the reading room, as far as they fit behind the desk.
  void _readers(Canvas canvas) {
    // Leave room for the tag of the latest book at the left end of the case. It
    // has the same size in pixels everywhere, so on a small phone it takes up
    // more of the wall.
    final from = plan.caseFrom + math.max(128, 104 / plan.u), to = plan.w - 96;
    final fit = math.min(readers.length, to < from ? 0 : ((to - from) / 50).floor() + 1);
    for (var i = 0; i < fit; i++) {
      final x = from + i * 50;
      paintFigure(
        canvas,
        Offset(x, 150),
        74,
        readers[i].face,
        sitting: true,
        lids: i.isOdd ? .55 : .35,
      );
      final on = light.lamps;
      final glass = Rect.fromCenter(center: Offset(x + 25, 114), width: 24, height: 9);
      canvas
        ..drawRect(Rect.fromLTWH(x + 24, 114, 2, 24), Paint()..color = light.brass)
        ..drawCircle(
          glass.bottomCenter,
          26,
          Paint()
            ..shader = ui.Gradient.radial(glass.bottomCenter, 26, [
              const Color(0xFFFFE08A).withValues(alpha: .12 + .5 * on),
              const Color(0x00FFE08A),
            ]),
        )
        ..drawRRect(
          RRect.fromRectAndCorners(
            glass,
            topLeft: const Radius.circular(9),
            topRight: const Radius.circular(9),
            bottomLeft: const Radius.circular(2),
            bottomRight: const Radius.circular(2),
          ),
          Paint()..color = Color.lerp(const Color(0xFF2E9A6B), const Color(0xFF7BE0A8), on * .6)!,
        )
        ..drawRect(
          Rect.fromLTWH(glass.left + 2, glass.bottom - 1.6, 20, 2),
          Paint()..color = Color.lerp(light.brass, const Color(0xFFFFF3C4), on)!,
        );
    }
  }

  @override
  bool shouldRepaint(HallPainter old) =>
      old.plan != plan ||
      old.shelf.key != shelf.key ||
      old.light != light ||
      old.readers.length != readers.length;
}

/// A book in the case behind the desk, too far away for its title.
void paintSpine(Canvas canvas, Book book, Rect b, LibraryLight light) {
  final look = BookLook(book, light: light.on);
  final p = Paint()..color = look.cloth;
  canvas
    ..drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(b.left, b.top, b.right - .7, b.bottom),
        topLeft: const Radius.circular(1.4),
        topRight: const Radius.circular(1.4),
      ),
      p,
    )
    ..drawRect(
      Rect.fromLTRB(b.right - .7 - b.width * .2, b.top + 1, b.right - .7, b.bottom),
      p..color = look.deep,
    )
    ..drawRect(
      Rect.fromLTWH(b.left, b.top + 4 + book.thick * 3, b.width - .7, 1.7),
      p..color = look.ink.withValues(alpha: .8),
    )
    ..drawRect(
      Rect.fromLTWH(b.left + b.width * .2, b.bottom - 9, b.width * .5, 5),
      p..color = look.paper,
    );
}
