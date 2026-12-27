import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../campus/store.dart' show Dice, stableHash;
import '../campus/transit.dart';
import '../design/hues.dart';
import '../design/type.dart';
import 'sky.dart';

/// How much the ground is flattened because we look at it from the side: lengths
/// down the picture are multiplied by this.
const groundTilt = .62;

/// What can stand beside the road, or float on a pond.
enum RoadsideKind { tree, gulmohar, house, bush, tower, hall, boat }

/// One thing beside the road. [at] is the point where it stands.
typedef RoadsideThing = ({RoadsideKind kind, Offset at, double size, int seed});

/// The land one route runs through. Built once for a width and an hour.
class RoadLand {
  RoadLand(this.route, this.width, this.hour, this.dim) : tone = SkyTone.at(hour, dim: dim) {
    final d = Dice(stableHash(route.id));
    var y = 74.0;
    for (final (i, s) in route.stops.indexed) {
      if (i > 0) y += (74 + (s.minute - route.stops[i - 1].minute) * 6.5).clamp(96, 132);
      stops.add(Offset(width * (i.isEven ? .2 + d.unit() * .07 : .74 + d.unit() * .07), y));
      names.add(
        TextPainter(
          text: TextSpan(
            text: s.name,
            style: T.style(13.5, 660, width: 96, height: 1.1).tint(Hues.slipInk),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: width * .42),
      );
    }
    length = y + 96;
    // Down at every stop, across in between.
    for (var i = 1; i < stops.length; i++) {
      final a = toGround(stops[i - 1]), b = toGround(stops[i]);
      final pull = (b.dy - a.dy) * .6;
      _legs.add(
        (Path()
              ..moveTo(a.dx, a.dy)
              ..cubicTo(a.dx, a.dy + pull, b.dx, b.dy - pull, b.dx, b.dy))
            .computeMetrics()
            .first,
      );
    }
    final end = toGround(stops.last), start = toGround(stops.first);
    road
      ..moveTo(start.dx - 60, start.dy - 150)
      ..quadraticBezierTo(start.dx, start.dy - 90, start.dx, start.dy);
    for (final leg in _legs) {
      road.extendWithPath(leg.extractPath(0, leg.length), Offset.zero);
    }
    road.quadraticBezierTo(end.dx, end.dy + 150, width + 60, end.dy + 260);
    _furnish(d);
    ground = _paintGround();
  }

  final BusRoute route;
  final double width;
  final double hour;
  final double dim;
  final SkyTone tone;

  /// Where the road passes each stop.
  final stops = <Offset>[];
  final names = <TextPainter>[];
  final things = <RoadsideThing>[];
  final ponds = <Rect>[];

  /// The whole road, on the ground before it is flattened.
  final road = Path();
  final _legs = <ui.PathMetric>[];
  late final double length;
  late final ui.Picture ground;

  static Offset toGround(Offset o) => Offset(o.dx, o.dy / groundTilt);
  static Offset _seen(Offset o) => Offset(o.dx, o.dy * groundTilt);

  void dispose() {
    ground.dispose();
    for (final n in names) {
      n.dispose();
    }
  }

  /// Whether the road is right of the middle at stop [i]. The shelter and the sign
  /// stand to the left of it then, otherwise to the right.
  bool _right(int i) => stops[i].dx > width / 2;

  Rect shelter(int i) =>
      Rect.fromCenter(center: stops[i] + Offset(_right(i) ? -44 : 44, -13), width: 30, height: 28);
  Rect sign(int i) {
    final w = names[i].width + 18, s = shelter(i);
    return Rect.fromLTWH(_right(i) ? s.left - w - 4 : s.right + 4, s.center.dy - 8, w, 25);
  }

  (int, double) _leg(double progress) {
    final minute = progress.clamp(0, 1) * route.minutes;
    for (var i = 1; i < route.stops.length; i++) {
      final a = route.stops[i - 1].minute, b = route.stops[i].minute;
      if (minute <= b || i == route.stops.length - 1) {
        return (i - 1, ((minute - a) / (b - a)).clamp(0.0, 1.0));
      }
    }
    return (0, 0);
  }

  /// Where the bus is, and which way it points on the ground.
  ({Offset at, double heading}) place(double progress) {
    final (i, t) = _leg(progress);
    final p = _legs[i].getTangentForOffset(_legs[i].length * t)!;
    return (at: _seen(p.position), heading: math.atan2(p.vector.dy, p.vector.dx));
  }

  /// The dashes on the road between the bus and [stop]. They run towards the stop
  /// as [flow] grows, one dash further for every 1.
  Path ahead(double progress, int stop, double flow) {
    final out = Path();
    final (from, t) = _leg(progress);
    const step = 26.0, dash = 13.0;
    var next = (flow % 1 - 1) * step;
    for (var i = from; i < stop; i++) {
      final leg = _legs[i];
      final begin = i == from ? leg.length * t + 34 : 0.0;
      for (; begin + next < leg.length; next += step) {
        if (next > -dash) {
          out.addPath(leg.extractPath(begin + math.max(0, next), begin + next + dash), Offset.zero);
        }
      }
      next -= leg.length - begin;
    }
    return out;
  }

  void _furnish(Dice d) {
    final free = <Rect>[
      for (var i = 0; i < stops.length; i++) sign(i).expandToInclude(shelter(i)).inflate(5),
    ];
    final m = road.computeMetrics().first;
    for (var at = 0.0; at < m.length; at += 14) {
      free.add(
        Rect.fromCenter(center: _seen(m.getTangentForOffset(at)!.position), width: 50, height: 34),
      );
    }
    bool put(Rect r) {
      if (free.any(r.overlaps)) return false;
      free.add(r);
      return true;
    }

    // Campus stands where the road begins.
    final side = _right(0) ? -1.0 : 1.0;
    for (final (kind, x, y, size) in [
      (RoadsideKind.tower, .3, -16.0, 92.0),
      (RoadsideKind.hall, .5, -20.0, 40.0),
      (RoadsideKind.gulmohar, .68, -14.0, 66.0),
    ]) {
      final at = Offset(stops.first.dx + side * width * x, stops.first.dy + y);
      things.add((kind: kind, at: at, size: size, seed: 3));
      free.add(Rect.fromLTRB(at.dx - size * .55, at.dy - size, at.dx + size * .55, at.dy + 4));
    }
    // And something worth the ride where it ends.
    final last = stops.last, far = _right(stops.length - 1) ? -1.0 : 1.0;
    if (route.id != 'r-lake') {
      final at = Offset(last.dx + far * width * .42, last.dy - 34);
      if (put(Rect.fromLTRB(at.dx - 46, at.dy - 52, at.dx + 60, at.dy + 4))) {
        things.add((kind: RoadsideKind.hall, at: at, size: 46, seed: 5));
      }
    }
    // Water lies outside the bends, cut off by the edge of the picture.
    for (var i = 1; i < stops.length; i++) {
      if (route.id == 'r-lake' ? !const [2, 5].contains(i) && i != 3 : i != 2) continue;
      final big = route.id == 'r-lake';
      final r = Rect.fromCenter(
        center: Offset(_right(i) ? width * .02 : width * .99, stops[i].dy + 22),
        width: width * (big ? .52 : .36),
        height: big ? 84 : 54,
      );
      final clear = Rect.fromCenter(center: r.center, width: r.width * .86, height: r.height * .8);
      if (free.any(clear.overlaps)) continue;
      ponds.add(r);
      free.add(r);
      if (big) {
        things.add((
          kind: RoadsideKind.boat,
          at: Offset(_right(i) ? r.right - 46 : r.left + 50, r.center.dy + 6),
          size: 30,
          seed: i,
        ));
      }
    }
    for (var y = 24.0; y < length + 420; y += 21) {
      for (var k = 0; k < 7; k++) {
        final x = (d.unit() * 1.08 - .04) * width;
        // The further from campus, the more people live there.
        final built = d.unit() < .16 + .5 * (y / length).clamp(0, 1);
        final kind = built
            ? RoadsideKind.house
            : (d.chance(.16)
                  ? RoadsideKind.gulmohar
                  : (d.chance(.3) ? RoadsideKind.bush : RoadsideKind.tree));
        final size = switch (kind) {
          RoadsideKind.house => 27.0 + d.next(9),
          RoadsideKind.gulmohar => 54.0 + d.next(18),
          RoadsideKind.bush => 11.0 + d.next(5),
          _ => 32.0 + d.next(20),
        };
        final half = switch (kind) {
          RoadsideKind.house => size * .74,
          RoadsideKind.gulmohar => size * .52,
          RoadsideKind.bush => size,
          _ => size * .36,
        };
        if (put(Rect.fromLTRB(x - half, y - size, x + half, y + 5))) {
          things.add((kind: kind, at: Offset(x, y), size: size, seed: d.next(90)));
        }
      }
    }
    things.sort((a, b) => a.at.dy.compareTo(b.at.dy));
  }

  /// Fields, water and road. They never change, so they are drawn once.
  ui.Picture _paintGround() {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final d = Dice(stableHash(route.id) + 5);
    final p = Paint()..color = tone.on(const Color(0xFF6FAE5F));
    canvas.drawRect(Rect.fromLTRB(-10, -60, width + 10, length + 700), p);
    // A patchwork of fields that share their corners.
    const deep = 92.0;
    final rows = ((length + 700) / deep).ceil();
    Offset corner(int row, int col) {
      final k = Dice(row * 71 + col * 13 + 7);
      return Offset(
        col * width / 2.4 - 20 + (row.isOdd ? width * .16 : -width * .08) + (k.unit() - .5) * 46,
        row * deep - 50 + (k.unit() - .5) * 34,
      );
    }

    const crops = [
      Color(0xFF86C06A),
      Color(0xFFE9C75F),
      Color(0xFF9CCB6E),
      Color(0xFF63A65C),
      Color(0xFFD9B36A),
      Color(0xFF7DB968),
      Color(0xFFB7D377),
    ];
    final furrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    for (var r = 0; r < rows; r++) {
      for (var c = -1; c < 4; c++) {
        final field = Path()
          ..addPolygon([
            corner(r, c),
            corner(r, c + 1),
            corner(r + 1, c + 1),
            corner(r + 1, c),
          ], true);
        final crop = crops[d.next(crops.length)];
        canvas
          ..drawPath(field, p..color = tone.on(crop))
          ..save()
          ..clipPath(field);
        if (d.chance(.72)) {
          furrow.color = tone.on(Color.lerp(crop, const Color(0xFF4F7A3A), .3)!);
          final lean = d.unit() * 90 - 45, from = corner(r, c);
          for (var x = -60.0; x < width * .7; x += 11) {
            canvas.drawLine(from + Offset(x, -30), from + Offset(x + lean, 150), furrow);
          }
        }
        canvas
          ..restore()
          ..drawPath(field, furrow..color = tone.on(const Color(0xFF4C8C4B)));
      }
    }
    for (final r in ponds) {
      canvas
        ..drawOval(r.inflate(6), p..color = tone.on(const Color(0xFFEAD49A)))
        ..drawOval(r, p..color = Color.lerp(tone.on(const Color(0xFF4FA9D6)), tone.middle, .25)!)
        ..drawOval(
          Rect.fromLTWH(r.left + 8, r.top + 5, r.width - 16, r.height * .5),
          p..color = Color.lerp(tone.on(const Color(0xFF7CC6E6)), tone.low, .3)!,
        );
      for (var i = 0; i < 4; i++) {
        final at =
            r.center + Offset((d.unit() - .5) * r.width * .7, (.05 + d.unit() * .28) * r.height);
        canvas
          ..drawOval(
            Rect.fromCenter(center: at, width: 13, height: 6),
            p..color = tone.on(const Color(0xFF4E9C58)),
          )
          ..drawCircle(at - const Offset(0, 2), 2, p..color = tone.on(const Color(0xFFF6B7D0)));
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(1, groundTilt)
      ..drawPath(
        road,
        line
          ..strokeWidth = 50
          ..color = tone.on(const Color(0xFFEBD8A6)),
      )
      ..drawPath(
        road,
        line
          ..strokeWidth = 40
          ..color = tone.on(const Color(0xFFFFF4E2)),
      )
      ..drawPath(
        road,
        line
          ..strokeWidth = 36
          ..color = tone.on(const Color(0xFF6B6478)),
      );
    final m = road.computeMetrics().first;
    line
      ..strokeWidth = 2.4
      ..color = tone.on(const Color(0xFFFFF4E2)).withValues(alpha: .75);
    for (var at = 0.0; at < m.length; at += 26) {
      canvas.drawPath(m.extractPath(at, at + 12), line);
    }
    canvas.restore();
    // A bay in the tarmac at every stop.
    for (var i = 0; i < stops.length; i++) {
      final s = shelter(i);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s.center.dx, s.bottom), width: 44, height: 15),
        p..color = tone.on(const Color(0xFFD9CDBB)),
      );
    }
    return rec.endRecording();
  }
}
