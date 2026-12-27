import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'face_sheet.dart';
import 'hall_cat.dart';
import 'hall_layout.dart';
import 'hall_motion.dart';
import 'hall_palette.dart';

/// Names, colours and icons of the four marks, the same on the benches and in
/// the list.
extension MarkLook on Mark {
  String get label => switch (this) {
    Mark.present => 'Here',
    Mark.late => 'Late',
    Mark.absent => 'Absent',
    Mark.excused => 'Excused',
  };
  Color get color => switch (this) {
    Mark.present => const Color(0xFF1A7A4C),
    Mark.late => const Color(0xFFFFC23D),
    Mark.absent => const Color(0xFFC4302B),
    Mark.excused => const Color(0xFFFFFDF6),
  };
  IconData get icon => switch (this) {
    Mark.present => Icons.check_rounded,
    Mark.late => Icons.schedule_rounded,
    Mark.absent => Icons.close_rounded,
    Mark.excused => Icons.description_rounded,
  };
}

/// The benches and everyone behind them, back row first, so each row stands
/// in front of the one above it.
class HallRowsPainter extends CustomPainter {
  HallRowsPainter({
    required this.layout,
    required this.motion,
    required this.sheet,
    required this.palette,
    required this.time,
    required this.dim,
    this.spot,
    this.names,
    this.dots = const {},
  }) : super(repaint: Listenable.merge([motion, time, dim, ?spot]));

  final HallLayout layout;
  final HallMotion motion;
  final FaceSheet? sheet;
  final HallPalette palette;
  final ValueNotifier<double> time;

  /// 0 with the lights on, 1 between classes.
  final ValueNotifier<double> dim;

  /// Where a spotlight falls, and how wide it is.
  final ValueNotifier<(Offset, double)?>? spot;

  /// First names written on the benches, one per seat.
  final List<TextPainter>? names;

  /// Seats with a chalk dot: they had their turn.
  final Set<int> dots;

  final _p = Paint()..isAntiAlias = true;
  final _image = Paint()..filterQuality = FilterQuality.medium;
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, r) in layout.rows.indexed) {
      for (var s = r.first; s < r.first + r.count; s++) {
        _seat(canvas, r, s);
      }
      for (var s = r.first; s < math.min(r.first + r.count, motion.sitters.length); s++) {
        _person(canvas, size, r, s);
      }
      _bench(canvas, size, r, i);
      for (var s = r.first; s < math.min(r.first + r.count, motion.sitters.length); s++) {
        _onDesk(canvas, r, s);
      }
    }
    _light(canvas, size);
    _cat(canvas, size);
    for (final r in layout.rows) {
      for (var s = r.first; s < math.min(r.first + r.count, motion.sitters.length); s++) {
        _marks(canvas, r, s);
      }
    }
  }

  void _seat(Canvas canvas, HallRow r, int s) {
    final d = layout.deskAt(s);
    final w = r.face * .58;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(d.dx - w / 2, d.dy - r.face * .4, w, r.face * .5),
        topLeft: Radius.circular(w * .24),
        topRight: Radius.circular(w * .24),
      ),
      _p..color = palette.seat,
    );
  }

  void _person(Canvas canvas, Size size, HallRow r, int s) {
    final who = motion.sitters[s];
    if (who.walk <= 0 || who.away >= .995) return;
    final f = r.face;
    final d = layout.deskAt(s);
    var x = d.dx;
    var bob = 0.0;
    if (who.walk < 1) {
      // In from the nearer wall, along the row, then down into the seat.
      final k = 1 - Curves.easeOutSine.transform(who.walk);
      x = d.dx + (d.dx < size.width / 2 ? -1 : 1) * k * (size.width * .55 + f);
      bob =
          -math.sin(who.walk * 26).abs() * f * .05 * math.min(1, k * 8) -
          f * .1 * math.min(1, k * 10);
    }
    final sway = math.sin(time.value * 1.1 + s * 1.7) * f * .008;
    final side = f * (.94 + .06 * who.up);
    // Up from the bench and down again, a little long on the way and a little
    // wide on landing.
    final high = who.hop * f * .2 + math.max(0, who.stand) * f * .27;
    final wide = side * (1 - .04 * who.hop + .05 * who.land),
        tall = side * (1 + .05 * who.hop - .06 * who.land);
    final foot =
        d.dy +
        (x == d.dx ? 0 : layout.bend(r, x) - layout.bend(r, d.dx)) +
        side * .1 +
        (1 - who.up) * f * .09 +
        who.away * f * .84 +
        bob +
        sway -
        high;
    final box = Rect.fromLTWH(x - wide / 2, foot - tall, wide, tall);
    if (sheet == null) return;
    final from = sheet!.cellOf(s);
    void draw(ui.Image faces, double alpha) {
      _image.color = Color.fromRGBO(255, 255, 255, alpha);
      canvas.drawImageRect(faces, from, box, _image);
      // The picture ends at the shirt. Its last lines are stretched down to
      // where the person sat, so that no gap shows under them.
      if (high > .5) {
        canvas.drawImageRect(
          faces,
          Rect.fromLTRB(from.left, from.bottom - 4, from.right, from.bottom - 2),
          Rect.fromLTRB(box.left, box.bottom - 1, box.right, box.bottom + high),
          _image,
        );
      }
    }

    if (who.lit < 1) draw(sheet!.pencil, 1);
    if (who.lit > 0) {
      draw(sheet!.colour, who.lit);
      _blink(canvas, who, box, s);
    }
  }

  /// Everybody blinks every few seconds. Only then is a face painted anew, instead
  /// of copied from the [sheet].
  void _blink(Canvas canvas, Sitter who, Rect box, int s) {
    if (who.lit < 1 || who.hop > 0 || box.width < 40) return;
    final t = (time.value + s * 1.37) % (4.1 + s % 7 * .4);
    if (t > .15) return;
    canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(box.width / 100);
    paintFace(canvas, who.person.face, lids: math.sin(t / .15 * math.pi));
    canvas.restore();
  }

  void _bench(Canvas canvas, Size size, HallRow r, int i) {
    final w = size.width;
    final last = i == layout.rows.length - 1;
    final deep = last ? r.tall * .5 : layout.rows[i + 1].tall * 1.05;
    double y(double x) => r.desk + layout.bend(r, x);
    Path band(double from, double to) => Path()
      ..moveTo(0, y(0) + from)
      ..quadraticBezierTo(w / 2, 2 * r.desk - y(0) + from, w, y(w) + from)
      ..lineTo(w, y(w) + to)
      ..quadraticBezierTo(w / 2, 2 * r.desk - y(0) + to, 0, y(0) + to)
      ..close();
    final slab = r.face * .1;
    final front = names == null ? r.tall * .33 : r.tall * .4;
    canvas
      ..drawPath(band(0, deep + 30), _p..color = palette.riser)
      ..drawPath(band(slab, front), _p..color = palette.bench);
    // Joints between the boards, one between every second pair of seats.
    _line
      ..color = palette.seam
      ..strokeWidth = 1.4;
    for (var k = 2; k < r.count; k += 2) {
      final x = r.left + (k - .5) * r.pitch;
      canvas.drawLine(Offset(x, y(x) + slab), Offset(x, y(x) + front - .5), _line);
    }
    canvas
      ..drawPath(band(slab, slab + 2.2), _p..color = palette.seam)
      ..drawPath(band(-1, slab), _p..color = palette.benchTop);
  }

  /// Names on the bench, and a dot for whoever had their turn.
  void _onDesk(Canvas canvas, HallRow r, int s) {
    final d = layout.deskAt(s);
    if (names case final names?) {
      final t = names[s];
      t.paint(
        canvas,
        Offset(
          d.dx - t.width / 2,
          d.dy + r.face * .1 + (r.tall * .4 - r.face * .1 - t.height) / 2 + .5,
        ),
      );
    }
    if (dots.contains(s)) {
      canvas.drawCircle(
        d + Offset(r.face * .34, r.face * .02),
        r.face * .055,
        _p..color = palette.board,
      );
    }
  }

  /// Someone always finds the warm spot in an empty hall. They are gone as
  /// soon as the lights come up.
  void _cat(Canvas canvas, Size size) {
    if (dim.value < .5 || spot != null || layout.rows.length < 3) return;
    final r = layout.rows[2];
    final x = size.width * .3;
    paintHallCat(
      canvas,
      Offset(x, r.desk + layout.bend(r, x) + 1),
      r.face * 1.35,
      time.value,
      (dim.value - .5) * 2,
      dark: palette.shade.computeLuminance() < .009,
    );
  }

  void _light(Canvas canvas, Size size) {
    final low = dim.value;
    final spot = this.spot?.value;
    if (low <= 0 && spot == null) return;
    final all = Rect.fromLTRB(0, layout.top - 3, size.width, size.height);
    if (spot == null) {
      canvas.drawRect(all, _p..color = palette.shade.withValues(alpha: .5 * low));
      return;
    }
    final (at, r) = spot;
    final hole = Rect.fromCenter(center: at, width: r * 2, height: r * 2.1);
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(all)
          ..addOval(hole),
        _p..color = palette.shade.withValues(alpha: .74 * low),
      )
      ..drawOval(hole, _p..color = const Color(0xFFFFE9B0).withValues(alpha: .16 * low));
  }

  void _marks(Canvas canvas, HallRow r, int s) {
    final who = motion.sitters[s];
    final f = r.face;
    final d = layout.deskAt(s);
    if (who.since < .95) {
      // A tick rises from everyone the finger passes.
      final t = who.since / .95;
      final size = f * .17 * Moves.bouncy.transform((t * 2.6).clamp(0, 1));
      final c = d + Offset(f * .3, -f * (.62 + .2 * Curves.easeOut.transform(t)));
      final fade = 1 - ((t - .6) / .4).clamp(0.0, 1.0);
      canvas.drawCircle(c, size, _p..color = Mark.present.color.withValues(alpha: fade));
      _glyph(canvas, Mark.present, c, size, Colors.white.withValues(alpha: fade));
    }
    final b = who.badge;
    if (b < .02 || who.mark == null || who.mark == Mark.present) return;
    final mark = who.mark!;
    final gone = who.away;
    final size = math.max(8.0, f * .19) * b;
    final c = d + Offset(f * .3 * (1 - gone), -f * (.6 - .39 * gone));
    if (mark == Mark.excused) {
      // A note left on the desk.
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(-.1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: size * 1.9, height: size * 2.2),
          Radius.circular(size * .2),
        ),
        _p..color = mark.color,
      );
      _line
        ..color = Hues.slipInk
        ..strokeWidth = size * .2;
      for (final y in const [-.5, 0.0, .5]) {
        canvas.drawLine(
          Offset(-size * .5, size * y),
          Offset(size * (y == .5 ? .1 : .5), size * y),
          _line,
        );
      }
      canvas.restore();
      return;
    }
    canvas.drawCircle(c, size, _p..color = mark.color);
    _glyph(canvas, mark, c, size, mark == Mark.late ? Hues.slipInk : Colors.white);
  }

  void _glyph(Canvas canvas, Mark m, Offset c, double r, Color ink) {
    _line
      ..color = ink
      ..strokeWidth = math.max(1.2, r * .26);
    Offset at(double x, double y) => c + Offset(x, y) * r;
    switch (m) {
      case Mark.present:
        canvas.drawPath(
          Path()
            ..moveTo(at(-.42, .03).dx, at(-.42, .03).dy)
            ..lineTo(at(-.1, .36).dx, at(-.1, .36).dy)
            ..lineTo(at(.45, -.32).dx, at(.45, -.32).dy),
          _line,
        );
      case Mark.late:
        canvas.drawPath(
          Path()
            ..moveTo(at(0, -.5).dx, at(0, -.5).dy)
            ..lineTo(c.dx, c.dy)
            ..lineTo(at(.38, .2).dx, at(.38, .2).dy),
          _line,
        );
      case Mark.absent || Mark.excused:
        canvas
          ..drawLine(at(-.33, -.33), at(.33, .33), _line)
          ..drawLine(at(.33, -.33), at(-.33, .33), _line);
    }
  }

  @override
  bool shouldRepaint(HallRowsPainter old) =>
      old.layout != layout ||
      old.sheet != sheet ||
      old.palette != palette ||
      old.names != names ||
      old.dots != dots ||
      old.spot != spot;
}
