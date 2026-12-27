import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'buildings.dart';
import 'plan_ink.dart';
import 'walks.dart';

/// Which part of the sheet is on the screen. [middle] is in the units of the
/// sheet, and [zoom] is 1 when all of it shows.
@immutable
class PlanCamera {
  const PlanCamera(this.middle, this.zoom);
  final Offset middle;
  final double zoom;

  static PlanCamera lerp(PlanCamera a, PlanCamera b, double t) {
    final zoom = math.exp(ui.lerpDouble(math.log(a.zoom), math.log(b.zoom), t)!);
    // Moves in step with the zoom, so that it flies straight at the building.
    final way = (a.zoom - b.zoom).abs() < .01
        ? t
        : (1 / a.zoom - 1 / zoom) / (1 / a.zoom - 1 / b.zoom);
    return PlanCamera(Offset.lerp(a.middle, b.middle, way)!, zoom);
  }
}

/// The sheet of paper: where the drawing lies on the screen and how large.
class PlanSheet {
  PlanSheet(this.area) : k = math.min(area.width / 350, area.height / 236) {
    size = area.size / k;
    walks = Walks(size);
  }

  /// The part of the screen kept for the drawing.
  final Rect area;

  /// Pixels for one unit of the sheet.
  final double k;
  late final Size size;
  late final Walks walks;

  PlanCamera get whole => PlanCamera(size.center(Offset.zero), 1);

  /// The camera close enough to see the rooms of [b].
  PlanCamera close(Building b) => PlanCamera(
    walks.at(b.place) + Offset(0, b.size.height * .06),
    math.min(area.width * .66 / (b.size.width * k), area.height * .56 / (b.size.height * k)),
  );

  Offset toScreen(Offset p, PlanCamera c) => area.center + (p - c.middle) * k * c.zoom;

  /// The foot of the [i]th of [n] pins on the roof of [b], three to a row.
  Offset roof(Building b, int i, int n, PlanCamera c) =>
      toScreen(walks.at(b.place) - Offset(0, b.size.height / 2), c) +
      Offset((i % 3 - (math.min(3, n) - 1) / 2) * (k < .8 ? 27 : 33), -4 - (i ~/ 3) * 30);
}

/// Everything on the drawing that can be worked out once: the lines, ready to
/// be drawn bit by bit, and the lettering.
class PlanArt {
  /// [pins] counts the jobs at every building.
  PlanArt(
    this.sheet,
    this.ink, {
    required String date,
    required String count,
    required Map<String, int> pins,
  }) {
    for (final p in University.places) {
      final b = Building.of(p);
      buildings[p.id] = b;
      _walls[p.id] = b.walls.computeMetrics().toList();
      _inside[p.id] = b.inside.computeMetrics().toList();
      // A small sheet only has room for the names of buildings with a job.
      if (sheet.k > .75 || pins.containsKey(p.id)) {
        _names[p.id] = _word(_short[p.id] ?? p.name.split(' ').first, 11.5, ink.line, 600);
      }
    }
    final taken = [
      for (final MapEntry(key: id, value: n) in pins.entries)
        if (buildings[id] case final b?)
          for (var i = 0; i < n; i++)
            if (sheet.roof(b, i, n, sheet.whole) case final foot)
              Rect.fromLTRB(foot.dx - 15, foot.dy - 36, foot.dx + 15, foot.dy + 3),
    ];
    _names.forEach((id, name) => _aside[id] = _place(buildings[id]!, name, taken));
    _paved = sheet.walks.paved;
    _title = [
      _word('Campus plan', 12.5, ink.line, 720),
      _word(date, 11.5, ink.soft, 560),
      _word(count, 12.5, ink.line, 720),
    ];
    _north = _word('N', 12, ink.line, 720);
    _long = _word('420 m', 11, ink.soft, 560);
  }
  final PlanSheet sheet;
  final PlanInk ink;
  final buildings = <String, Building>{};
  final _walls = <String, List<ui.PathMetric>>{};
  final _inside = <String, List<ui.PathMetric>>{};
  final _names = <String, TextPainter>{};

  /// How far a name is moved to the side, so that no pin stands on it.
  final _aside = <String, double>{};
  late final Path _paved;
  late final List<TextPainter> _title;
  late final TextPainter _north, _long;

  /// Names for the places where the first word of the full name does not do.
  static const _short = {'gate': 'Gate', 'admin': 'Clock Tower', 'bus': 'Bus Bay'};

  /// Names are lettered a little smaller on a small sheet.
  double get _lettering => math.min(1.15, .7 + sheet.k * .3);

  /// How far to the side [name] has to go so that it misses the pins in
  /// [taken]. 0 is under the middle of the building, and also the answer when
  /// no place is free.
  double _place(Building b, TextPainter name, List<Rect> taken) {
    final at = sheet.toScreen(
          sheet.walks.at(b.place) + Offset(0, b.size.height / 2 + 1),
          sheet.whole,
        ),
        s = _lettering;
    final most = math.max(0.0, (b.size.width * sheet.k - name.width * s) / 2) + 12;
    for (final aside in [0.0, -most * .5, most * .5, -most, most]) {
      final box = Rect.fromLTWH(
        at.dx + aside - name.width * s / 2,
        at.dy + 2,
        name.width * s,
        name.height * s,
      );
      if (!taken.any(box.overlaps)) return aside;
    }
    return 0;
  }

  static TextPainter _word(String text, double size, Color color, double weight) => TextPainter(
    text: TextSpan(text: text, style: T.style(size, weight, width: 94, height: 1.1).tint(color)),
    textDirection: TextDirection.ltr,
  )..layout();

  void dispose() {
    for (final p in [..._names.values, ..._title, _north, _long]) {
      p.dispose();
    }
  }

  static final _hatch = Path();
  static Path _lines() {
    if (_hatch.computeMetrics().isEmpty) {
      for (var x = -60.0; x < 60; x += 2.4) {
        _hatch
          ..moveTo(x, 30)
          ..lineTo(x + 60, -30);
      }
    }
    return _hatch;
  }

  /// Paints the sheet, [drawn] of the way done. [near] is 1 when the camera is
  /// at [focus], whose [room] is then marked.
  void paint(
    Canvas canvas,
    Size size,
    PlanCamera camera, {
    required double drawn,
    String? focus,
    Rect? room,
    double near = 0,
  }) {
    _paper(canvas, size, camera);
    canvas
      ..save()
      ..translate(sheet.area.center.dx, sheet.area.center.dy)
      ..scale(sheet.k * camera.zoom)
      ..translate(-camera.middle.dx, -camera.middle.dy);
    // Lines get thicker as you come closer, but not as much as the building.
    final fine = 1 / math.sqrt(camera.zoom);
    Paint pen(double width, Color color, [double alpha = 1]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * fine
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: color.a * alpha);
    double step(double from, double to) => ((drawn - from) / (to - from)).clamp(0.0, 1.0);

    _land(canvas, pen, step(0, .4), 1 - near);
    final roads = Curves.easeOut.transform(step(.05, .4));
    if (roads > 0) {
      canvas
        ..drawPath(_paved, pen(5.6, ink.soft, .75 * roads)..strokeWidth = 6.4)
        ..drawPath(_paved, pen(5, ink.paper, roads)..strokeWidth = 5.2);
    }
    var i = 0;
    for (final MapEntry(key: id, value: b) in buildings.entries) {
      final from = .1 + i++ * .045;
      _building(
        canvas,
        b,
        pen,
        walls: Curves.easeInOut.transform(step(from, from + .26)),
        inside: step(from + .14, from + .4),
        room: id == focus ? room : null,
        near: id == focus ? near : 0,
        dim: focus != null && id != focus ? near * .55 : 0,
        fine: fine,
      );
    }
    _margin(canvas, pen, step(.75, 1), 1 - near);
    canvas.restore();
    _names.forEach((id, name) => _name(canvas, camera, id, name, step(.7, .95) * (1 - near)));
  }

  void _paper(Canvas canvas, Size size, PlanCamera camera) {
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * .3, size.height * .3),
          size.longestSide * .9,
          [ink.paper, ink.paper, ink.shade],
          const [0, .35, 1],
        ),
    );
    // Squared paper that zooms with the drawing.
    final step = 10 * sheet.k * camera.zoom, zero = sheet.toScreen(Offset.zero, camera);
    final line = Paint()..strokeWidth = 1;
    for (final down in const [true, false]) {
      final at = down ? zero.dy : zero.dx, end = down ? size.height : size.width;
      for (var i = (-at / step).ceil(); at + i * step < end; i++) {
        final v = at + i * step, strong = i % 5 == 0;
        line.color = ink.soft.withValues(alpha: strong ? .2 : .09);
        canvas.drawLine(
          down ? Offset(0, v) : Offset(v, 0),
          down ? Offset(size.width, v) : Offset(v, size.height),
          line,
        );
      }
    }
  }

  void _land(Canvas canvas, Paint Function(double, Color, [double]) pen, double t, double trees) {
    if (t == 0) return;
    final w = sheet.size.width, h = sheet.size.height;
    // Contour lines of the hill the campus lies on.
    for (var i = 0; i < 4; i++) {
      final y = h * (.02 + i * .3);
      canvas.drawPath(
        Path()
          ..moveTo(-w * .4, y)
          ..cubicTo(w * .2, y - 34 + i * 9, w * .42, y + 40, w * .8, y + 6)
          ..cubicTo(w, y - 14, w * 1.2, y - 24, w * 1.4, y),
        pen(.7, ink.soft, .3 * t),
      );
    }
    final p = pen(.8, ink.soft, .75 * trees);
    for (final (i, at) in Walks.trees.indexed) {
      final c = Offset(at.dx * w, at.dy * h),
          r = (4.4 + i % 3 * 1.3) * Curves.easeOutBack.transform(((t * 1.6) - i * .03).clamp(0, 1));
      if (r <= 0) continue;
      canvas
        ..drawCircle(c, r, p)
        ..drawLine(c - Offset(r * .4, 0), c + Offset(r * .4, 0), p)
        ..drawLine(c - Offset(0, r * .4), c + Offset(0, r * .4), p);
    }
  }

  void _building(
    Canvas canvas,
    Building b,
    Paint Function(double, Color, [double]) pen, {
    required double walls,
    required double inside,
    required Rect? room,
    required double near,
    required double dim,
    required double fine,
  }) {
    if (walls == 0) return;
    final at = sheet.walks.at(b.place);
    final fade = 1 - dim;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..drawPath(
        b.walls,
        Paint()..color = Color.lerp(ink.paper, ink.shade, .5)!.withValues(alpha: walls),
      );
    if (b.solid != null && inside > 0) {
      canvas
        ..save()
        ..clipPath(b.solid!)
        ..drawPath(_lines(), pen(.7, ink.soft, .9 * inside * fade))
        ..restore()
        ..drawPath(b.solid!, pen(.8, ink.soft, inside * fade));
    }
    if (room != null && near > 0) {
      canvas
        ..drawRect(room, Paint()..color = ink.mark.withValues(alpha: .3 * near))
        ..drawRect(room, pen(1.8, ink.mark, near));
    }
    _trace(canvas, _inside[b.place.id]!, inside, pen(.8, ink.soft, fade));
    _trace(canvas, _walls[b.place.id]!, walls, pen(1.8, ink.line, fade));
    // Measurements, for the building the camera is at.
    if (near > 0) {
      final box = b.box.inflate(5.5);
      _measure(
        canvas,
        box.bottomLeft + const Offset(5.5, 0),
        box.bottomRight - const Offset(5.5, 0),
        pen(.9, ink.soft, near),
      );
      _measure(
        canvas,
        box.topRight + const Offset(0, 5.5),
        box.bottomRight - const Offset(0, 5.5),
        pen(.9, ink.soft, near),
      );
      for (final (length, turned) in [(b.size.width, false), (b.size.height, true)]) {
        final word = _word(
          '${(length * 1.2).toStringAsFixed(1)} m',
          11.5,
          ink.soft.withValues(alpha: near),
          560,
        );
        final s = fine * .62;
        canvas
          ..save()
          ..translate(turned ? box.right + 5 : 0, turned ? 0 : box.bottom + 5);
        if (turned) canvas.rotate(-math.pi / 2);
        canvas
          ..scale(s)
          ..drawRect(
            Rect.fromCenter(center: Offset.zero, width: word.width + 8, height: word.height),
            Paint()..color = ink.paper.withValues(alpha: near),
          );
        word.paint(canvas, Offset(-word.width / 2, -word.height / 2));
        word.dispose();
        canvas.restore();
      }
    }
    canvas.restore();
  }

  /// Draws [t] of a set of lines, all of them growing at once.
  static void _trace(Canvas canvas, List<ui.PathMetric> lines, double t, Paint p) {
    if (t == 0) return;
    for (final m in lines) {
      canvas.drawPath(m.extractPath(0, m.length * t), p);
    }
  }

  /// A line with a tick at both ends.
  static void _measure(Canvas canvas, Offset a, Offset b, Paint p) {
    final tick = Offset.fromDirection((b - a).direction + math.pi * .75, 2.4);
    canvas
      ..drawLine(a, b, p)
      ..drawLine(a - tick, a + tick, p)
      ..drawLine(b - tick, b + tick, p);
  }

  /// What the draughtsman puts around a drawing: its title, north, and a scale.
  void _margin(Canvas canvas, Paint Function(double, Color, [double]) pen, double t, double fade) {
    final show = t * fade;
    if (show <= 0) return;
    final w = sheet.size.width, h = sheet.size.height;
    if (show < 1) canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: show));
    final x = w - 7;
    _measure(canvas, Offset(x, h * .06), Offset(x, h * .97), pen(.9, ink.soft));
    canvas
      ..save()
      ..translate(x, h * .3)
      ..rotate(-math.pi / 2)
      ..drawRect(
        Rect.fromCenter(center: Offset.zero, width: _long.width + 8, height: 8),
        Paint()..color = ink.paper,
      );
    _long.paint(canvas, Offset(-_long.width / 2, -_long.height / 2));
    canvas.restore();
    final north = Offset(w - 26, h * .08);
    canvas
      ..drawCircle(north, 8, pen(.9, ink.soft))
      ..drawPath(
        Path()..addPolygon([
          north + const Offset(0, -14),
          north + const Offset(3.6, 5),
          north + const Offset(0, 2),
          north + const Offset(-3.6, 5),
        ], true),
        Paint()..color = ink.line,
      );
    _north.paint(canvas, north + Offset(-_north.width / 2, 9));
    // The title block.
    final wide = math.max(_title[0].width + _title[2].width + 25, 126.0);
    final block = Rect.fromLTWH(1, h - 32, wide, 31);
    final split = block.right - _title[2].width - 13;
    canvas
      ..drawRect(block, Paint()..color = ink.paper)
      ..drawRect(block, pen(1.4, ink.line))
      ..drawLine(Offset(split, block.top), Offset(split, block.bottom), pen(1, ink.line));
    _title[0].paint(canvas, block.topLeft + const Offset(6, 3.4));
    _title[1].paint(canvas, block.topLeft + const Offset(6, 16.4));
    _title[2].paint(canvas, Offset(split + 6.5, block.center.dy - _title[2].height / 2));
    if (show < 1) canvas.restore();
  }

  void _name(Canvas canvas, PlanCamera camera, String id, TextPainter name, double alpha) {
    if (alpha <= .02) return;
    final b = buildings[id]!;
    final at = sheet.toScreen(sheet.walks.at(b.place) + Offset(0, b.size.height / 2), camera);
    canvas
      ..save()
      ..translate(at.dx + _aside[id]!, at.dy + 3)
      ..scale(_lettering);
    final box = Rect.fromCenter(
      center: Offset(0, name.height / 2),
      width: name.width + 5,
      height: name.height,
    );
    if (alpha < 1) canvas.saveLayer(box, Paint()..color = Colors.white.withValues(alpha: alpha));
    canvas.drawRect(box, Paint()..color = ink.paper.withValues(alpha: .82));
    name.paint(canvas, Offset(-name.width / 2, 0));
    if (alpha < 1) canvas.restore();
    canvas.restore();
  }
}

/// Paints the ring that a coffee cup has left on the drawing, with radius [r]
/// around [c].
void paintCoffeeRing(Canvas canvas, Offset c, double r, PlanInk ink) {
  final wet = Paint()
    ..style = PaintingStyle.stroke
    ..color = ink.ring.withValues(alpha: .34);
  for (var i = 0; i < 26; i++) {
    final a = i * math.pi * 2 / 26;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r + math.sin(i * 2.3) * .7),
      a,
      math.pi * 2 / 26 + .015,
      false,
      wet..strokeWidth = 2.6 + math.sin(i * 1.1) * 1.7,
    );
  }
  canvas
    ..drawCircle(c, r, Paint()..color = ink.ring.withValues(alpha: .07))
    ..drawCircle(c + Offset(r * 1.25, r * .7), 2.6, Paint()..color = ink.ring.withValues(alpha: .3))
    ..drawCircle(
      c + Offset(r * 1.42, r * .4),
      1.4,
      Paint()..color = ink.ring.withValues(alpha: .3),
    );
}
