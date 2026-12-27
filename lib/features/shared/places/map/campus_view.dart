import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/core.dart';
import 'campus_life.dart';
import 'campus_plate.dart';
import 'iso.dart';
import 'layout.dart';
import 'place_springs.dart';

/// Where the drawing sits on the screen: its origin, and pixels per unit.
@immutable
class Camera {
  const Camera(this.origin, this.zoom);
  final Offset origin;
  final double zoom;

  Offset toScreen(Offset world) => origin + world * zoom;
  Offset toWorld(Offset screen) => (screen - origin) / zoom;

  /// Flies from [a] to [b], getting nearer at an even pace.
  static Camera between(Camera a, Camera b, double t) {
    final zoom = a.zoom * math.pow(b.zoom / a.zoom, t);
    final way = a.zoom == b.zoom ? t : (zoom - a.zoom) / (b.zoom - a.zoom);
    return Camera(Offset.lerp(a.origin, b.origin, way)!, zoom);
  }

  @override
  bool operator ==(Object other) => other is Camera && other.origin == origin && other.zoom == zoom;
  @override
  int get hashCode => Object.hash(origin, zoom);
}

/// A walk shown on the map. `drawn` is how much of the way is marked on the
/// ground and `done` how much of it is walked, both from 0 to 1. `wear` is the
/// colour of the walker's clothes.
typedef Walk = ({Track track, double drawn, double done, Color wear});

/// The living campus, seen through [camera]. It paints only; whoever uses it
/// handles touch, with [placeAt] and [flagHit].
class CampusView extends StatefulWidget {
  const CampusView({
    super.key,
    required this.life,
    required this.camera,
    required this.springs,
    this.walk,
    this.names = false,
    this.covered = const [],
    this.onOpen,
  });
  final CampusLife life;
  final ValueNotifier<Camera> camera;
  final PlaceSprings springs;

  /// The walk being shown, with how much of the path is drawn and walked.
  final ValueNotifier<Walk?>? walk;

  /// Writes the name under every place, not only on the flag.
  final bool names;

  /// Where buttons lie over the picture. Names and flags keep clear of them.
  final List<Rect> covered;

  /// For screen readers: what happens when a place is activated.
  final ValueChanged<String>? onOpen;

  /// The id of the place under a finger, or null. A near miss counts too, so
  /// that small places are easy to hit.
  static String? placeAt(Offset screen, Camera camera) {
    final w = camera.toWorld(screen);
    for (final p in Layout.order.reversed) {
      if (Layout.outline(p.id).contains(w)) return p.id;
    }
    final reach = 24 / camera.zoom;
    String? near;
    var best = reach;
    for (final p in Layout.order) {
      final d = (Layout.outline(p.id).getBounds().center - w).distance;
      if (d < best) (near, best) = (p.id, d);
    }
    return near;
  }

  @override
  State<CampusView> createState() => _CampusViewState();
}

class _CampusViewState extends State<CampusView> {
  final _plate = CampusPlate();
  final _wind = _Wind();

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    _plate.show(widget.life, context.hues.dark ? .22 : 0);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _CampusPainter(_plate, widget.camera, widget.springs, widget.walk, time),
          ),
        ),
        CustomPaint(
          painter: _FlagPainter(
            _plate.tone,
            widget.camera,
            widget.springs,
            time,
            context.calm ? null : _wind,
            widget.names,
            widget.covered,
            widget.onOpen,
          ),
        ),
      ],
    );
  }
}

class _CampusPainter extends CustomPainter {
  _CampusPainter(this.plate, this.camera, this.springs, this.walk, this.time)
    : super(repaint: Listenable.merge([time, camera, springs, walk]));
  final CampusPlate plate;
  final ValueNotifier<Camera> camera;
  final PlaceSprings springs;
  final ValueNotifier<Walk?>? walk;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final cam = camera.value;
    final going = walk?.value;
    canvas
      ..clipRect(Offset.zero & size)
      ..save()
      ..translate(cam.origin.dx, cam.origin.dy)
      ..scale(cam.zoom);
    if (going == null) {
      plate.paint(canvas, time.value, springs);
    } else {
      final (at, way) = going.track.at(going.done * going.track.length);
      plate.paint(
        canvas,
        time.value,
        springs,
        trail: (b) => _trail(b, going),
        walker: (
          at,
          (b) => paintWalker(
            b.canvas,
            iso(at.dx, at.dy),
            19,
            b.tone,
            wear: going.wear,
            bag: const Color(0xFFFFC42E),
            phase: going.done < 1 ? time.value * 2.4 : 0,
            right: way.dx - way.dy >= 0,
          ),
        ),
      );
    }
    canvas.restore();
  }

  /// A dotted line along the paths, brighter where you have been.
  void _trail(IsoBrush b, Walk walk) {
    final length = walk.track.length;
    const gap = 5.4;
    b.flat(0, () {
      for (var d = 0.0; d <= length * walk.drawn; d += gap) {
        final (o, _) = walk.track.at(d);
        final walked = d <= walk.done * length;
        b.canvas
          ..drawCircle(o, 1.9, b.glow(const Color(0xFFFFFFFF)))
          ..drawCircle(o, 1.25, b.glow(walked ? const Color(0xFFDB3515) : const Color(0xFF5B5470)));
      }
      if (walk.drawn < 1) return;
      final end = walk.track.points.last;
      b.canvas
        ..drawCircle(end, 5.6, b.glow(const Color(0xFFFFFFFF)))
        ..drawCircle(end, 4, b.glow(const Color(0xFFDB3515)))
        ..drawCircle(end, 1.6, b.glow(const Color(0xFFFFFFFF)));
    });
  }

  @override
  bool shouldRepaint(_CampusPainter old) => true;
}

/// How much longer a flag is than its name, for the margins, a small arrow and
/// the notch.
const _flagTail = 42.0;

/// Swings a flag round its pole when the other side has more room.
class _Wind {
  final Map<String, double> _sides = {};
  double _last = 0, _way = 0;

  /// Moves on to [time], and forgets every flag that is not in [up].
  void blow(double time, Iterable<String> up) {
    _way = (time - _last).clamp(0.0, .05) * 8;
    _last = time;
    _sides.removeWhere((id, _) => !up.contains(id));
  }

  /// The side the flag of [id] is on while it swings towards [to]. 1 is right,
  /// -1 is left, and at 0 the cloth is seen from the edge.
  double side(String id, double to) {
    final was = _sides[id] ?? to;
    return math.sin((_sides[id] = was + (to - was).clamp(-_way, _way)) * math.pi / 2);
  }
}

/// Name flags. They keep their size on the screen however near the camera is.
class _FlagPainter extends CustomPainter {
  _FlagPainter(
    this.tone,
    this.camera,
    this.springs,
    this.time,
    this.wind,
    this.names,
    this.covered,
    this.onOpen,
  ) : super(repaint: Listenable.merge([time, camera, springs]));
  final SkyTone tone;
  final ValueNotifier<Camera> camera;
  final PlaceSprings springs;
  final ValueNotifier<double> time;

  /// Null in calm mode, where flags change sides at once.
  final _Wind? wind;
  final bool names;
  final List<Rect> covered;
  final ValueChanged<String>? onOpen;

  static final Map<String, TextPainter> _words = {};

  static TextPainter _word(String id) => _words[id] ??= TextPainter(
    text: TextSpan(
      text: University.place(id).name,
      style: T.label.size(15).weight(680).tint(Hues.slipInk),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static final Map<String, TextPainter> _labels = {};

  static TextPainter _label(String id) => _labels[id] ??= TextPainter(
    text: TextSpan(text: University.place(id).name, style: T.small.weight(640).tint(Hues.slipInk)),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (names) _names(canvas, size);
    wind?.blow(time.value, springs.flags);
    for (final id in springs.flags.toList()) {
      _flag(canvas, size, id, springs.flagOf(id));
    }
  }

  /// Where the label of a place goes: the first spot that no building in front
  /// covers.
  static final Map<String, Offset> _spots = {
    for (final p in Layout.order)
      p.id: () {
        final r = Layout.plot(p.id);
        final spots = [
          iso(r.right, r.bottom, -6),
          iso(r.center.dx, r.bottom, -6),
          iso(r.right, r.center.dy, -6),
          iso(r.center.dx, r.center.dy, Layout.heightOf(p.id) * .8),
        ];
        final front = Layout.order.skip(Layout.order.indexOf(p) + 1);
        return spots.firstWhere(
          (o) => !front.any((f) => Layout.outline(f.id).getBounds().inflate(5).contains(o)),
          orElse: () => spots.last,
        );
      }(),
  };

  /// Small labels on every place. The chosen one has its flag, and nothing may
  /// cover it.
  void _names(Canvas canvas, Size size) {
    final cam = camera.value;
    final show = ((cam.zoom - 1.05) / .3).clamp(0.0, 1.0);
    if (show == 0) return;
    final taken = <Rect>[
      ...covered,
      for (final id in springs.flags)
        if (Layout.outline(id).getBounds() case final r) ...[
          Rect.fromPoints(cam.toScreen(r.topLeft), cam.toScreen(r.bottomRight)).deflate(6),
          _flagBox(id, size, cam, covered),
        ],
    ];
    for (final p in Layout.order.reversed) {
      final alpha = show * (1 - springs.flagOf(p.id)).clamp(0.0, 1.0);
      if (alpha < .02) continue;
      final text = _label(p.id);
      final spot = cam.toScreen(_spots[p.id]!), half = text.width / 2 + 8;
      if (!(Offset.zero & size).contains(spot)) continue;
      // A name at the rim moves in rather than being cut.
      final box = Rect.fromCenter(
        center: Offset(spot.dx.clamp(half + 6, size.width - half - 6), spot.dy),
        width: half * 2,
        height: text.height + 7,
      );
      if (taken.any(box.overlaps)) continue;
      taken.add(box);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()..color = const Color(0xFFFFF4E2).withValues(alpha: .94 * alpha),
      );
      if (alpha > .5) text.paint(canvas, box.topLeft + const Offset(8, 3.5));
    }
  }

  void _flag(Canvas canvas, Size size, String id, double up) {
    if (up <= .01) return;
    final cam = camera.value;
    final foot =
        cam.toScreen(Layout.top(id)) - Offset(0, math.max(0, springs.liftOf(id)) * cam.zoom);
    final text = _word(id);
    final long = text.width + _flagTail, high = 27.0;
    final to = _fliesLeft(id, size, cam, covered) ? -1.0 : 1.0;
    final side = wind?.side(id, to) ?? to;
    final top = foot - Offset(0, 35 * up);
    canvas
      ..drawLine(
        foot,
        top,
        Paint()
          ..color = const Color(0xFF4A3A32)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(top, 3.4, Paint()..color = const Color(0xFFF2B21E));
    final open = ((up - .25) / .75).clamp(0.0, 1.15);
    if (open <= 0) return;
    double wave(double x) => math.sin(x / 17 - time.value * 3.4) * 2 * (x / long);
    final edge = <Offset>[];
    const n = 14;
    for (var i = 0; i <= n; i++) {
      final x = long * i / n;
      edge.add(Offset(x, wave(x)));
    }
    final cloth = Path()..moveTo(0, 0);
    for (final o in edge) {
      cloth.lineTo(o.dx, o.dy);
    }
    cloth.lineTo(long - 9, high / 2 + wave(long - 9));
    for (final o in edge.reversed) {
      cloth.lineTo(o.dx, o.dy + high);
    }
    cloth.close();
    canvas
      ..save()
      ..translate(top.dx, top.dy + 3)
      ..scale(side * open, 1)
      ..drawPath(cloth.shift(const Offset(1, 3)), Paint()..color = const Color(0x33160E22))
      ..drawPath(cloth, Paint()..color = const Color(0xFFFFF4E2));
    if (side < 0) {
      canvas
        ..translate(long, 0)
        ..scale(-1, 1);
    }
    final left = side < 0 ? 20.0 : 10.0;
    text.paint(canvas, Offset(left, (high - text.height) / 2 + wave(long * .45)));
    // On the tab, touching the flag opens the map there.
    if (!names) {
      final tip = Offset(left + text.width + 11, high / 2 + 1 + wave(long * .8));
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx - 4, tip.dy - 4.4)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - 4, tip.dy + 4.4),
        Paint()
          ..color = Hues.slipInkSoft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final p in Layout.order)
          if (Layout.outline(p.id).getBounds() case final r)
            CustomPainterSemantics(
              rect: _reach(
                Rect.fromPoints(
                  camera.value.toScreen(r.topLeft),
                  camera.value.toScreen(r.bottomRight),
                ),
              ),
              properties: SemanticsProperties(
                button: true,
                label: p.name,
                hint: p.note,
                textDirection: TextDirection.ltr,
                onTap: onOpen == null ? null : () => onOpen!(p.id),
              ),
            ),
      ];

  /// [r] made large enough for a finger where the building is small.
  static Rect _reach(Rect r) => Rect.fromCenter(
    center: r.center,
    width: math.max(r.width, 46),
    height: math.max(r.height, 46),
  );

  @override
  bool shouldRepaint(_FlagPainter old) =>
      old.tone != tone || old.names != names || !listEquals(old.covered, covered);

  @override
  bool shouldRebuildSemantics(_FlagPainter old) => false;
}

/// Whether [screen] is on the raised flag.
bool flagHit(
  Offset screen,
  Size size,
  Camera camera,
  PlaceSprings springs, {
  List<Rect> covered = const [],
}) {
  final id = springs.chosen;
  if (id == null) return false;
  return _flagBox(id, size, camera, covered).inflate(6).contains(screen);
}

/// Where the flag of a place flies once it is up.
Rect _flagBox(String id, Size size, Camera camera, List<Rect> covered) =>
    _flagOn(id, camera, left: _fliesLeft(id, size, camera, covered));

Rect _flagOn(String id, Camera camera, {required bool left}) {
  final foot = camera.toScreen(Layout.top(id));
  final long = _FlagPainter._word(id).width + _flagTail;
  return Rect.fromLTWH(left ? foot.dx - long : foot.dx, foot.dy - 37, long, 34);
}

/// A flag flies to the right, unless less of it is lost on the left: over the
/// edge of the screen or under a button.
bool _fliesLeft(String id, Size size, Camera camera, List<Rect> covered) {
  double lost(bool left) {
    final box = _flagOn(id, camera, left: left);
    return covered
        .where(box.overlaps)
        .fold(
          math.max(0.0, box.right - size.width + 8) + math.max(0.0, 8 - box.left),
          (sum, r) => sum + r.intersect(box).width,
        );
  }

  return lost(true) < lost(false);
}
