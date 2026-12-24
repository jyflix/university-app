import 'dart:math' as math;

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

  static Camera lerp(Camera a, Camera b, double t) => Camera(Offset.lerp(a.origin, b.origin, t)!, a.zoom + (b.zoom - a.zoom) * t);

  @override
  bool operator ==(Object other) => other is Camera && other.origin == origin && other.zoom == zoom;
  @override
  int get hashCode => Object.hash(origin, zoom);
}

/// Someone out for a walk on the map: how much of the way is marked, and how
/// much of it is walked.
typedef Walk = ({Track track, double drawn, double done, Color wear});

/// The living campus, seen through [camera]. It paints only; whoever uses it
/// handles touch, with [placeAt] and [flagHit].
class CampusView extends StatefulWidget {
  const CampusView({super.key, required this.life, required this.camera, required this.springs, this.walk, this.names = false, this.onOpen});
  final CampusLife life;
  final ValueNotifier<Camera> camera;
  final PlaceSprings springs;

  /// The walk being shown, with how much of the path is drawn and walked.
  final ValueNotifier<Walk?>? walk;

  /// Writes the name under every place, not only on the flag.
  final bool names;

  /// For screen readers: what happens when a place is activated.
  final ValueChanged<String>? onOpen;

  /// The place under a finger. Generous around small ones.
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

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    _plate.show(widget.life, context.hues.dark ? .22 : 0);
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(child: CustomPaint(painter: _CampusPainter(_plate, widget.camera, widget.springs, widget.walk, time))),
      CustomPaint(painter: _FlagPainter(_plate.tone, widget.camera, widget.springs, time, widget.names, widget.onOpen)),
    ]);
  }
}

class _CampusPainter extends CustomPainter {
  _CampusPainter(this.plate, this.camera, this.springs, this.walk, this.time) : super(repaint: Listenable.merge([time, camera, springs, walk]));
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
      plate.paint(canvas, time.value, springs,
          trail: (b) => _trail(b, going),
          walker: (
            at,
            (b) => paintWalker(b.canvas, iso(at.dx, at.dy), 19, b.tone, wear: going.wear, bag: const Color(0xFFFFC42E), phase: going.done < 1 ? time.value * 2.4 : 0, right: way.dx - way.dy >= 0)
          ));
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

/// Name flags. They keep their size on the screen however near the camera is.
class _FlagPainter extends CustomPainter {
  _FlagPainter(this.tone, this.camera, this.springs, this.time, this.names, this.onOpen) : super(repaint: Listenable.merge([time, camera, springs]));
  final SkyTone tone;
  final ValueNotifier<Camera> camera;
  final PlaceSprings springs;
  final ValueNotifier<double> time;
  final bool names;
  final ValueChanged<String>? onOpen;

  static final Map<String, TextPainter> _words = {};

  static TextPainter _word(String id) => _words[id] ??= TextPainter(text: TextSpan(text: University.place(id).name, style: T.label.size(15).weight(680).tint(Hues.slipInk)), textDirection: TextDirection.ltr)..layout();

  static final Map<String, TextPainter> _labels = {};

  static TextPainter _label(String id) => _labels[id] ??= TextPainter(text: TextSpan(text: University.place(id).name, style: T.small.weight(640).tint(Hues.slipInk)), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (names) _names(canvas, size);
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
        final spots = [iso(r.right, r.bottom, -6), iso(r.center.dx, r.bottom, -6), iso(r.right, r.center.dy, -6), iso(r.center.dx, r.center.dy, Layout.heightOf(p.id) * .8)];
        final front = Layout.order.skip(Layout.order.indexOf(p) + 1);
        return spots.firstWhere((o) => !front.any((f) => Layout.outline(f.id).getBounds().inflate(5).contains(o)), orElse: () => spots.last);
      }(),
  };

  /// Small labels on every place. The chosen one has its flag, and nothing may
  /// cover it.
  void _names(Canvas canvas, Size size) {
    final cam = camera.value;
    final show = ((cam.zoom - 1.05) / .3).clamp(0.0, 1.0);
    if (show == 0) return;
    final taken = <Rect>[
      for (final id in springs.flags)
        if (Layout.outline(id).getBounds() case final r) ...[Rect.fromPoints(cam.toScreen(r.topLeft), cam.toScreen(r.bottomRight)).deflate(6), _flagBox(id, size, cam)],
    ];
    for (final p in Layout.order.reversed) {
      final alpha = show * (1 - springs.flagOf(p.id)).clamp(0.0, 1.0);
      if (alpha < .02) continue;
      final text = _label(p.id);
      final box = Rect.fromCenter(center: cam.toScreen(_spots[p.id]!), width: text.width + 16, height: text.height + 7);
      if (!box.overlaps(Offset.zero & size) || taken.any(box.overlaps)) continue;
      taken.add(box);
      canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xFFFFF4E2).withValues(alpha: .94 * alpha));
      if (alpha > .5) text.paint(canvas, box.topLeft + const Offset(8, 3.5));
    }
  }

  void _flag(Canvas canvas, Size size, String id, double up) {
    if (up <= .01) return;
    final cam = camera.value;
    final foot = cam.toScreen(Layout.top(id)) - Offset(0, math.max(0, springs.liftOf(id)) * cam.zoom);
    final text = _word(id);
    final long = text.width + 30, high = 27.0;
    // Flies towards whichever side has room.
    final side = foot.dx + long > size.width - 8 ? -1.0 : 1.0;
    final top = foot - Offset(0, 35 * up);
    canvas
      ..drawLine(foot, top, Paint()
        ..color = const Color(0xFF4A3A32)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round)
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
    text.paint(canvas, Offset(side < 0 ? 20 : 10, (high - text.height) / 2 + wave(long * .45)));
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) => [
        for (final p in Layout.order)
          if (Layout.outline(p.id).getBounds() case final r)
            CustomPainterSemantics(
              rect: Rect.fromPoints(camera.value.toScreen(r.topLeft), camera.value.toScreen(r.bottomRight)),
              properties: SemanticsProperties(button: true, label: p.name, hint: p.note, textDirection: TextDirection.ltr, onTap: onOpen == null ? null : () => onOpen!(p.id)),
            ),
      ];

  @override
  bool shouldRepaint(_FlagPainter old) => old.tone != tone || old.names != names;

  @override
  bool shouldRebuildSemantics(_FlagPainter old) => false;
}

/// Whether [screen] is on the raised flag.
bool flagHit(Offset screen, Size size, Camera camera, PlaceSprings springs) {
  final id = springs.chosen;
  if (id == null) return false;
  return _flagBox(id, size, camera).inflate(6).contains(screen);
}

/// Where the flag of a place flies once it is up.
Rect _flagBox(String id, Size size, Camera camera) {
  final foot = camera.toScreen(Layout.top(id));
  final long = _FlagPainter._word(id).width + 30;
  final left = foot.dx + long > size.width - 8 ? foot.dx - long : foot.dx;
  return Rect.fromLTWH(left, foot.dy - 37, long, 34);
}
