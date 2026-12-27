import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/people.dart';
import '../campus/store.dart' show stableHash;
import '../face/face_avatar.dart';
import 'land.dart';
import 'road_land.dart';
import 'sky.dart';

/// What a [RoadPainter] shows at the moment: where the bus is and how far the
/// view has moved down the road. Call [tell] after a change to repaint.
class RoadSight extends ChangeNotifier {
  /// Progress of the bus as drawn.
  double at = 0;

  /// The part of the land that is at the horizon, in pixels from its start.
  double top = 0;
  void tell() => notifyListeners();
}

/// Paints a [RoadLand] under its sky, with the shelters, the signs and the bus.
/// The land begins at [horizon], in pixels from the top.
class RoadPainter extends CustomPainter {
  RoadPainter(
    this.land,
    this.view,
    this.time, {
    required this.horizon,
    required this.stop,
    required this.rider,
    required this.onStop,
  }) : super(repaint: Listenable.merge([view, time]));
  final RoadLand land;
  final RoadSight view;
  final ValueNotifier<double> time;
  final double horizon;
  final int? stop;
  final Person? rider;
  final ValueChanged<int>? onStop;

  /// Makes every sign a button for screen readers.
  @override
  SemanticsBuilderCallback? get semanticsBuilder => onStop == null
      ? null
      : (size) => [
          for (var i = 0; i < land.stops.length; i++)
            if (land
                    .sign(i)
                    .expandToInclude(land.shelter(i))
                    .inflate(8)
                    .shift(Offset(0, horizon - view.top))
                case final box when box.top > horizon - 20 && box.bottom < size.height)
              CustomPainterSemantics(
                rect: box,
                properties: SemanticsProperties(
                  button: true,
                  selected: i == stop,
                  label: '${land.route.stops[i].name} stop',
                  textDirection: TextDirection.ltr,
                  onTap: () => onStop!(i),
                ),
              ),
        ];

  @override
  bool shouldRebuildSemantics(RoadPainter oldDelegate) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = land.tone, t = time.value;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _above(canvas, size, t);
    // The brow of the hill we look over.
    final brow = Path()
      ..moveTo(0, horizon + 5)
      ..cubicTo(
        size.width * .3,
        horizon - 9,
        size.width * .62,
        horizon + 8,
        size.width,
        horizon - 6,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..save()
      ..clipPath(brow)
      ..translate(0, horizon - view.top)
      ..drawPicture(land.ground);
    if (stop case final s?) _wayTo(canvas, s, t);
    canvas
      ..translate(0, view.top - horizon)
      ..drawRect(
        Rect.fromLTRB(0, horizon - 10, size.width, horizon + 74),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, horizon - 8), Offset(0, horizon + 70), [
            tone.haze(const Color(0xFF6FAE5F), .5).withValues(alpha: .85),
            tone.haze(const Color(0xFF6FAE5F), .5).withValues(alpha: 0),
          ]),
      )
      ..restore()
      ..translate(0, horizon - view.top);
    for (final o in land.things) {
      final y = o.at.dy - view.top;
      if (y < 0 || y > size.height - horizon + 90) continue;
      _standing(canvas, o.at, y, () => _thing(canvas, o, tone, t));
    }
    for (var i = 0; i < land.stops.length; i++) {
      final y = land.stops[i].dy - view.top;
      if (y > 0) {
        _standing(canvas, land.shelter(i).bottomCenter, y, () => _shelter(canvas, i, tone, t));
      }
    }
    final bus = land.place(view.at);
    final y = bus.at.dy - view.top;
    if (y > -4) _standing(canvas, bus.at, y + 4, () => _bus(canvas, bus.at, bus.heading, tone));
    // The names stand in front of the rider's face.
    for (var i = 0; i < land.stops.length; i++) {
      final y = land.stops[i].dy - view.top;
      // Further up it is too far away to read.
      if (y >= 26) _standing(canvas, land.shelter(i).bottomCenter, y, () => _sign(canvas, i, tone));
    }
    canvas.restore();
  }

  /// Sun or moon and the clouds, kept to the right of a headline, and the far
  /// hills under it.
  void _above(Canvas canvas, Size size, double t) {
    final tone = land.tone, p = Paint();
    final day = land.hour > sunrise && land.hour < sunset;
    final c = Offset(size.width * .73, horizon * .36);
    final light = day ? const Color(0xFFFFF0C4) : const Color(0xFFF3EEDC);
    canvas
      ..drawCircle(
        c,
        74,
        Paint()
          ..shader = ui.Gradient.radial(c, 74, [
            light.withValues(alpha: day ? .6 : .3),
            light.withValues(alpha: 0),
          ]),
      )
      ..drawCircle(c, 21, p..color = light);
    if (!day) {
      canvas.drawCircle(
        c + const Offset(9, -6),
        18,
        p..color = Color.lerp(tone.top, tone.middle, .3)!,
      );
    }
    final cloud = Color.lerp(
      tone.middle,
      const Color(0xFFFFFFFF),
      .75 - tone.night * .62,
    )!.withValues(alpha: .85);
    paintCloud(
      canvas,
      Offset(size.width * .7 + math.sin(t * .021) * 26, horizon * .44),
      size.width * .24,
      cloud,
    );
    paintCloud(
      canvas,
      Offset(size.width * .98 - math.sin(t * .016) * 20, horizon * .24),
      size.width * .3,
      cloud,
    );
    final box = Size(size.width, horizon + 30);
    canvas
      ..drawPath(
        hillPath(box, horizon - 13, rise: 13, seed: 6),
        p..color = tone.haze(const Color(0xFF5B9C7F), .45),
      )
      ..drawPath(
        hillPath(box, horizon - 3, rise: 8, seed: 8),
        p..color = tone.haze(const Color(0xFF4F9271), .2),
      );
  }

  /// Things rise from behind the brow as they come nearer.
  void _standing(Canvas canvas, Offset foot, double y, VoidCallback draw) {
    final k = (.25 + y / 44).clamp(0.0, 1.0);
    if (k >= 1) return draw();
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(k)
      ..translate(-foot.dx, -foot.dy);
    draw();
    canvas.restore();
  }

  void _wayTo(Canvas canvas, int s, double t) {
    canvas
      ..save()
      ..scale(1, groundTilt)
      ..drawPath(
        land.ahead(view.at, s, t * .8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 6.5
          ..color = const Color(0xFFFFC93C),
      );
    final c = RoadLand.toGround(land.stops[s]);
    final wave = (t * .55) % 1;
    canvas
      ..drawCircle(c, 9, Paint()..color = const Color(0xFFFFC93C))
      ..drawCircle(c, 4, Paint()..color = const Color(0xFF3A3044))
      ..drawCircle(
        c,
        10 + wave * 22,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFC93C).withValues(alpha: (1 - wave) * .9),
      )
      ..restore();
  }

  void _thing(Canvas canvas, RoadsideThing o, SkyTone tone, double t) {
    switch (o.kind) {
      case RoadsideKind.tree:
        const leaves = [Color(0xFF3F8A52), Color(0xFF55994A), Color(0xFF2F7A5A)];
        paintTree(canvas, o.at, o.size, tone, leaf: leaves[o.seed % 3], seed: o.seed);
      case RoadsideKind.gulmohar:
        paintGulmohar(canvas, o.at, o.size, tone, time: t, seed: o.seed);
      case RoadsideKind.bush:
        final p = Paint()..color = tone.on(const Color(0xFF3F8A52));
        canvas
          ..drawOval(
            Rect.fromLTWH(o.at.dx - o.size, o.at.dy - o.size * .9, o.size * 1.2, o.size * .95),
            p,
          )
          ..drawOval(
            Rect.fromLTWH(
              o.at.dx - o.size * .3,
              o.at.dy - o.size * .72,
              o.size * 1.2,
              o.size * .76,
            ),
            p..color = tone.on(const Color(0xFF62A854)),
          );
      case RoadsideKind.house:
        _house(canvas, o, tone);
      case RoadsideKind.tower:
        paintClockTower(canvas, o.at, o.size, tone, hour: land.hour);
      case RoadsideKind.hall:
        paintBlock(
          canvas,
          Rect.fromLTWH(o.at.dx - o.size * .9, o.at.dy - o.size, o.size * 2.1, o.size),
          tone,
          Block(
            wall: o.seed == 3 ? const Color(0xFFF1B98C) : const Color(0xFFE79A86),
            floors: 2,
            bays: 5,
            arches: true,
          ),
          time: t,
        );
      case RoadsideKind.boat:
        final rock = math.sin(t * .9 + o.seed) * .05, p = Paint();
        canvas
          ..save()
          ..translate(o.at.dx + math.sin(t * .13 + o.seed) * 9, o.at.dy)
          ..rotate(rock)
          ..drawPath(
            Path()..addPolygon(const [Offset(-1, -5), Offset(-1, -33), Offset(-15, -7)], true),
            p..color = tone.on(const Color(0xFFFFF4E2)),
          )
          ..drawPath(
            Path()..addPolygon(const [Offset(2, -6), Offset(2, -29), Offset(14, -8)], true),
            p..color = tone.on(o.seed.isEven ? const Color(0xFFE5391C) : const Color(0xFFF2B21E)),
          )
          ..drawPath(
            Path()..addPolygon(const [
              Offset(-16, -5),
              Offset(17, -5),
              Offset(11, 2),
              Offset(-11, 2),
            ], true),
            p..color = tone.on(const Color(0xFF9A5434)),
          )
          ..restore();
    }
  }

  void _house(Canvas canvas, RoadsideThing o, SkyTone tone) {
    const walls = [
      Color(0xFFFFE3B8),
      Color(0xFFF6B79A),
      Color(0xFFBFDDE8),
      Color(0xFFF7D5DF),
      Color(0xFFFFF4E2),
    ];
    const roofs = [Color(0xFFC9553B), Color(0xFFB2473F), Color(0xFFD97B45), Color(0xFF7A6A8C)];
    final s = o.size, p = Paint();
    final wall = walls[o.seed % walls.length], roof = roofs[o.seed ~/ 5 % roofs.length];
    // The gable faces us, the long side runs back to the right.
    canvas
      ..save()
      ..translate(o.at.dx - s * .7, o.at.dy)
      ..drawRect(
        Rect.fromLTWH(s * .58, -s * .5, s * .8, s * .5),
        p..color = tone.on(Color.lerp(wall, const Color(0xFF5B4468), .26)!),
      )
      ..drawPath(
        Path()..addPolygon([
          const Offset(0, 0),
          Offset(0, -s * .5),
          Offset(s * .29, -s * .9),
          Offset(s * .58, -s * .5),
          Offset(s * .58, 0),
        ], true),
        p..color = tone.on(wall),
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(s * .27, -s * .97),
          Offset(s * 1.12, -s * .97),
          Offset(s * 1.44, -s * .46),
          Offset(s * .6, -s * .46),
        ], true),
        p..color = tone.on(roof),
      )
      ..drawPath(
        Path()..addPolygon([
          Offset(-s * .06, -s * .44),
          Offset(s * .27, -s * .97),
          Offset(s * .33, -s * .88),
          Offset(s * .03, -s * .4),
        ], true),
        p..color = tone.on(Color.lerp(roof, const Color(0xFF241C30), .25)!),
      );
    final lit = tone.night > .35 && o.seed % 4 != 0;
    final pane = lit ? const Color(0xFFFFD78A) : tone.on(const Color(0xFF6E94A8));
    canvas
      ..drawRect(
        Rect.fromLTWH(s * .2, -s * .3, s * .18, s * .3),
        p..color = tone.on(const Color(0xFF7A4A3A)),
      )
      ..drawRect(Rect.fromLTWH(s * .74, -s * .36, s * .16, s * .18), p..color = pane)
      ..drawRect(Rect.fromLTWH(s * 1.04, -s * .36, s * .16, s * .18), p)
      ..restore();
  }

  void _shelter(Canvas canvas, int i, SkyTone tone, double t) {
    final r = land.shelter(i), on = i == stop;
    final p = Paint();
    final post = tone.on(const Color(0xFF4A4258));
    canvas
      ..drawRect(
        Rect.fromLTRB(r.left + 3, r.top + 7, r.right - 3, r.bottom - 7),
        p..color = tone.on(const Color(0xFFCFE6EE)).withValues(alpha: .75),
      )
      ..drawRect(
        Rect.fromLTRB(r.left + 6, r.bottom - 9, r.right - 6, r.bottom - 6),
        p..color = tone.on(const Color(0xFFB56B3E)),
      )
      ..drawRect(Rect.fromLTWH(r.left + 2, r.top + 5, 2.4, r.height - 4), p..color = post)
      ..drawRect(Rect.fromLTWH(r.right - 4.4, r.top + 5, 2.4, r.height - 4), p)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left - 3, r.top, r.width + 6, 8),
          const Radius.circular(3),
        ),
        p..color = on ? const Color(0xFFFFC93C) : tone.on(const Color(0xFFDB3515)),
      );
    if (tone.night > .3) {
      canvas.drawCircle(
        r.center,
        26,
        Paint()
          ..shader = ui.Gradient.radial(r.center, 26, [
            const Color(0xFFFFE2A0).withValues(alpha: .5 * tone.night),
            const Color(0x00FFE2A0),
          ]),
      );
    }
  }

  void _sign(Canvas canvas, int i, SkyTone tone) {
    final on = i == stop, p = Paint();
    final s = land.sign(i), name = land.names[i];
    final gone = land.route.stops[i].minute < view.at * land.route.minutes - .4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(s.translate(0, 1.6), const Radius.circular(8)),
      p..color = const Color(0x40140F22),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(s, const Radius.circular(8)),
      p
        ..color = on
            ? const Color(0xFFFFC93C)
            : tone.on(const Color(0xFFFFFBF2), .28).withValues(alpha: gone ? .72 : 1),
    );
    name.paint(canvas, Offset(s.left + 9, s.center.dy - name.height / 2 + .5));
  }

  void _bus(Canvas canvas, Offset at, double heading, SkyTone tone) {
    paintBusFromAbove(canvas, at, heading, tone);
    final who = rider;
    if (who == null) return;
    final c = at - const Offset(0, 58);
    canvas
      ..drawPath(
        Path()..addPolygon([
          c + const Offset(-6, 15),
          c + const Offset(6, 15),
          c + const Offset(0, 25),
        ], true),
        Paint()..color = Colors.white,
      )
      ..drawCircle(c, 19, Paint()..color = Colors.white)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 16.5)))
      ..drawCircle(
        c,
        16.5,
        Paint()..color = FaceAvatar.backs[stableHash(who.id) % FaceAvatar.backs.length],
      )
      ..translate(c.dx - 16.5, c.dy - 16.5)
      ..scale(.33);
    paintFace(canvas, who.face, fine: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoadPainter old) =>
      old.land != land || old.horizon != horizon || old.stop != stop || old.rider != rider;
}

/// A campus bus on the ground at [at], pointing along [heading] (radians, on
/// the ground, a quarter turn is towards you). It is a real box, so it turns
/// smoothly through every bend.
void paintBusFromAbove(
  Canvas canvas,
  Offset at,
  double heading,
  SkyTone tone, {
  Color color = const Color(0xFFF2B21E),
  double size = 58,
}) {
  final long = size, wide = size * .4, tall = size * .42;
  final c = math.cos(heading), s = math.sin(heading);
  // A point on the bus: along it, across it, and up.
  Offset on(double x, double y, double z) =>
      at + Offset(c * x - s * y, (s * x + c * y) * groundTilt - z);
  Path quad(Offset a, Offset b, Offset c, Offset d) => Path()..addPolygon([a, b, c, d], true);
  final p = Paint();
  final l = long / 2, w = wide / 2;
  final glow = ((tone.night - .15) / .4).clamp(0.0, 1.0);

  canvas.drawPath(
    quad(
      on(-l - 2, -w - 3, 0),
      on(l + 2, -w - 3, 0),
      on(l + 2, w + 3, 0),
      on(-l - 2, w + 3, 0),
    ).shift(const Offset(5, 3)),
    p..color = const Color(0xFF140F22).withValues(alpha: .28),
  );
  if (glow > 0) {
    final from = on(l, 0, 0), to = on(l + size * 1.7, 0, 0);
    canvas.drawPath(
      quad(
        on(l, -w * .8, 2),
        on(l + size * 1.7, -w * 2.4, 0),
        on(l + size * 1.7, w * 2.4, 0),
        on(l, w * .8, 2),
      ),
      Paint()
        ..shader = ui.Gradient.linear(from, to, [
          const Color(0xFFFFEBAE).withValues(alpha: .6 * glow),
          const Color(0x00FFEBAE),
        ]),
    );
  }
  // Wheels peep out under the sides that face us.
  for (final x in [-l * .58, l * .58]) {
    for (final y in [-w + 2, w - 2]) {
      canvas.drawOval(
        Rect.fromCenter(center: on(x, y, 1.5), width: 4 + 7 * c.abs(), height: 9),
        p..color = tone.on(const Color(0xFF2A2433)),
      );
    }
  }
  final body = tone.on(color), shade = tone.on(Color.lerp(color, const Color(0xFF8A3A12), .34)!);
  final cream = tone.on(const Color(0xFFFFF4E2));
  final glass = Color.lerp(tone.on(const Color(0xFF3B4C63)), const Color(0xFFFFE3A0), glow * .9)!;
  const low = 4.0;

  void side(
    Offset Function(double along, double up) face,
    Color wall,
    int panes, {
    bool front = false,
    bool back = false,
  }) {
    canvas
      ..drawPath(quad(face(0, low), face(1, low), face(1, tall), face(0, tall)), p..color = wall)
      ..drawPath(
        quad(face(0, low + 4), face(1, low + 4), face(1, low + 8), face(0, low + 8)),
        p..color = cream,
      );
    p.color = glass;
    final gap = panes == 1 ? .09 : .035;
    for (var i = 0; i < panes; i++) {
      final a = gap + i * (1 - gap) / panes, b = (i + 1) * (1 - gap) / panes;
      canvas.drawPath(
        quad(face(a, tall * .5), face(b, tall * .5), face(b, tall * .88), face(a, tall * .88)),
        p,
      );
    }
    if (front || back) {
      p.color = front ? const Color(0xFFFFF7D6) : const Color(0xFFE5391C);
      for (final a in const [.14, .86]) {
        canvas.drawCircle(face(a, low + 6), 2.3, p);
      }
    }
  }

  // Only the sides turned towards us can be seen.
  if (c > 0) side((a, z) => on(-l + long * a, w, z), body, 5);
  if (c < 0) side((a, z) => on(l - long * a, -w, z), body, 5);
  if (s > 0) side((a, z) => on(l, w - wide * a, z), shade, 1, front: true);
  if (s < 0) side((a, z) => on(-l, -w + wide * a, z), shade, 1, back: true);
  final roof = quad(on(-l, -w, tall), on(l, -w, tall), on(l, w, tall), on(-l, w, tall));
  canvas
    ..drawPath(
      roof,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.4
        ..color = cream,
    )
    ..drawPath(roof, p..color = cream)
    ..drawPath(
      quad(
        on(-l + 5, -w + 4, tall),
        on(l - 6, -w + 4, tall),
        on(l - 6, w - 4, tall),
        on(-l + 5, w - 4, tall),
      ),
      p..color = Color.lerp(cream, body, .28)!,
    );
  for (final (x, y) in [(-l * .3, 4.5), (l * .4, 3.5)]) {
    canvas
      ..drawPath(
        quad(
          on(x - 7, y, tall),
          on(x + 7, y, tall),
          on(x + 7, y, tall + 3),
          on(x - 7, y, tall + 3),
        ),
        p..color = tone.on(const Color(0xFFBFB3A8)),
      )
      ..drawPath(
        quad(
          on(x - 7, -y, tall + 3),
          on(x + 7, -y, tall + 3),
          on(x + 7, y, tall + 3),
          on(x - 7, y, tall + 3),
        ),
        p..color = tone.on(const Color(0xFFE8DED0)),
      );
  }
}
