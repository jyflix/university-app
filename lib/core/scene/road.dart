import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/people.dart';
import '../campus/store.dart' show Dice, stableHash;
import '../campus/transit.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/ambient.dart';
import '../motion/motion.dart';
import '../ui/buttons.dart';
import 'land.dart';
import 'sky.dart';

/// A bus route as a road winding down through the country, seen from a hill.
/// The bus drives along it, stops are shelters with their names, and the sky
/// above is the sky of the hour.
///
/// It knows the route and nothing about who is looking, so a rider, a driver
/// and a guardian can all use it.
class RoadView extends StatefulWidget {
  const RoadView({
    super.key,
    required this.route,
    required this.progress,
    required this.hour,
    this.stop,
    this.onStop,
    this.rider,
    this.inset = const EdgeInsets.only(top: 210),
    this.movable = true,
  });

  final BusRoute route;

  /// How far the bus is along the whole route, 0 to 1, as
  /// [TransitStore.progress] gives it. It is updated in steps; the bus glides.
  final double progress;
  final double hour;

  /// Index of the stop to point out.
  final int? stop;

  /// A stop was tapped.
  final ValueChanged<int>? onStop;

  /// Someone on board whose face to show above the bus.
  final Person? rider;

  /// Parts covered by other things: a headline over the sky, a sheet below.
  /// The land begins at the top inset.
  final EdgeInsets inset;

  /// The road can be pushed up and down with a finger.
  final bool movable;

  @override
  State<RoadView> createState() => _RoadViewState();
}

class _RoadViewState extends State<RoadView> with SingleTickerProviderStateMixin {
  final _view = _Moving();
  late final _ticker = createTicker(_tick);
  _Country? _land;
  Size _size = Size.zero;
  Duration _before = Duration.zero;

  /// Progress per second while the bus catches up with [RoadView.progress].
  double _pace = 0;

  /// Pushed away from the bus by hand, and still sliding at this speed.
  bool _astray = false;
  double _slide = 0;

  /// The time between two reports of where the bus is.
  static const _beat = 3.2;

  @override
  void initState() {
    super.initState();
    _view.at = widget.progress;
  }

  @override
  void didUpdateWidget(RoadView old) {
    super.didUpdateWidget(old);
    if (old.route.id != widget.route.id || widget.progress < _view.at || context.calm) {
      _view.at = widget.progress;
      _pace = 0;
    } else if (old.progress != widget.progress) {
      _pace = (widget.progress - _view.at) / _beat;
    }
    if (old.route.id != widget.route.id || old.stop != widget.stop) _astray = false;
    _wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _land?.dispose();
    _view.dispose();
    super.dispose();
  }

  double get _room => _size.height - widget.inset.vertical;
  double _limit(double y) => y.clamp(0.0, math.max(0.0, _land!.length - _room));

  /// Where to look: at the bus, and at the chosen stop too if both fit.
  double _aim() {
    final bus = _land!.place(_view.at).at.dy;
    final stop = widget.stop == null ? bus : _land!.stops[widget.stop!].dy;
    if (stop <= bus) return _limit(bus - _room * .42);
    return _limit(math.min((bus + stop) / 2 - _room * .5, bus - 62));
  }

  void _wake() {
    // A new route gets its land, and its place to look at, in build.
    if (_land?.route.id != widget.route.id) return;
    if (context.calm) {
      _view
        ..at = widget.progress
        ..top = _astray ? _view.top : _aim()
        ..tell();
    } else if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min(.05, (now - _before).inMicroseconds / 1e6);
    _before = now;
    final left = widget.progress - _view.at;
    _view.at = left <= _pace * dt || _pace <= 0 ? widget.progress : _view.at + _pace * dt;
    var still = _view.at == widget.progress;
    if (_astray) {
      _view.top = _limit(_view.top + _slide * dt);
      _slide *= math.exp(-3.4 * dt);
      still = still && _slide.abs() < 6;
    } else {
      final gap = _aim() - _view.top;
      _view.top += gap * (1 - math.exp(-4.5 * dt));
      still = still && gap.abs() < .4;
    }
    _view.tell();
    if (still) _ticker.stop();
  }

  void _push(DragUpdateDetails d) {
    if (!_astray) setState(() => _astray = true);
    _slide = 0;
    _view
      ..top = _limit(_view.top - d.delta.dy)
      ..tell();
  }

  void _follow() {
    setState(() => _astray = false);
    _wake();
  }

  void _tap(TapUpDetails d) {
    final p = d.localPosition - Offset(0, widget.inset.top - _view.top);
    int? best;
    var near = 34.0;
    for (var i = 0; i < _land!.stops.length; i++) {
      final box = _land!.sign(i).expandToInclude(Rect.fromCircle(center: _land!.stops[i], radius: 16));
      final gap = (Offset(p.dx.clamp(box.left, box.right), p.dy.clamp(box.top, box.bottom)) - p).distance;
      if (gap < near) (best, near) = (i, gap);
    }
    if (best == null) return;
    Buzz.tick(context);
    widget.onStop?.call(best);
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final dim = context.hues.dark ? .22 : 0.0;
    // Ten minutes make no difference to the light.
    final hour = (widget.hour * 6).round() / 6;
    return LayoutBuilder(builder: (context, box) {
      final fresh = _land?.route.id != widget.route.id;
      final size = box.biggest;
      if (_land?.route.id != widget.route.id || _land?.width != size.width || _land?.hour != hour || _land?.dim != dim) {
        final old = _land;
        _land = _Country(widget.route, size.width, hour, dim);
        if (old != null) SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      final moved = size != _size;
      _size = size;
      if (fresh || moved && !_ticker.isActive) _view.top = _astray ? _limit(_view.top) : _aim();
      return Stack(fit: StackFit.expand, children: [
        Sky(hour: hour, dim: dim, sun: false, clouds: 0),
        RepaintBoundary(
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: '${widget.route.name} route, ${(widget.progress * 100).round()} percent driven',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: widget.onStop == null ? null : _tap,
              onVerticalDragUpdate: widget.movable ? _push : null,
              onVerticalDragEnd: widget.movable
                  ? (d) {
                      _slide = context.calm ? 0 : -d.velocity.pixelsPerSecond.dy;
                      _wake();
                    }
                  : null,
              child: CustomPaint(painter: _RoadPainter(_land!, _view, time, horizon: widget.inset.top, stop: widget.stop, rider: widget.rider, onStop: widget.onStop)),
            ),
          ),
        ),
        if (_astray)
          Positioned(
            right: 16,
            bottom: widget.inset.bottom + 14,
            child: RoundButton(Icons.directions_bus_rounded, label: 'Back to the bus', onTap: _follow, fill: const Color(0xFFFFF4E2), ink: Hues.slipInk),
          ),
      ]);
    });
  }
}

class _Moving extends ChangeNotifier {
  /// Progress of the bus as drawn.
  double at = 0;

  /// The part of the land that is at the horizon, in pixels from its start.
  double top = 0;
  void tell() => notifyListeners();
}

/// How much the ground is flattened by looking at it from the side.
const _tilt = .62;

enum _Kind { tree, gulmohar, house, bush, tower, hall, boat }

typedef _Thing = ({_Kind kind, Offset at, double size, int seed});

/// The land one route runs through. Built once for a width and an hour.
class _Country {
  _Country(this.route, this.width, this.hour, this.dim) : tone = SkyTone.at(hour, dim: dim) {
    final d = Dice(stableHash(route.id));
    var y = 74.0;
    for (final (i, s) in route.stops.indexed) {
      if (i > 0) y += (74 + (s.minute - route.stops[i - 1].minute) * 6.5).clamp(96, 132);
      stops.add(Offset(width * (i.isEven ? .2 + d.unit() * .07 : .74 + d.unit() * .07), y));
      names.add(TextPainter(text: TextSpan(text: s.name, style: T.style(13.5, 660, width: 96, height: 1.1).tint(Hues.slipInk)), textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…')..layout(maxWidth: width * .42));
    }
    length = y + 96;
    // Down at every stop, across in between.
    for (var i = 1; i < stops.length; i++) {
      final a = _ground(stops[i - 1]), b = _ground(stops[i]);
      final pull = (b.dy - a.dy) * .6;
      _legs.add((Path()
            ..moveTo(a.dx, a.dy)
            ..cubicTo(a.dx, a.dy + pull, b.dx, b.dy - pull, b.dx, b.dy))
          .computeMetrics()
          .first);
    }
    final end = _ground(stops.last), start = _ground(stops.first);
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
  final things = <_Thing>[];
  final ponds = <Rect>[];

  /// The whole road, on the ground before it is flattened.
  final road = Path();
  final _legs = <ui.PathMetric>[];
  late final double length;
  late final ui.Picture ground;

  static Offset _ground(Offset o) => Offset(o.dx, o.dy / _tilt);
  static Offset _seen(Offset o) => Offset(o.dx, o.dy * _tilt);

  void dispose() {
    ground.dispose();
    for (final n in names) {
      n.dispose();
    }
  }

  /// The road is on this side of the middle at stop [i]; its sign is on the
  /// other.
  bool _right(int i) => stops[i].dx > width / 2;

  Rect shelter(int i) => Rect.fromCenter(center: stops[i] + Offset(_right(i) ? -44 : 44, -13), width: 30, height: 28);
  Rect sign(int i) {
    final w = names[i].width + 18, s = shelter(i);
    return Rect.fromLTWH(_right(i) ? s.left - w - 4 : s.right + 4, s.center.dy - 8, w, 25);
  }

  (int, double) _leg(double progress) {
    final minute = progress.clamp(0, 1) * route.minutes;
    for (var i = 1; i < route.stops.length; i++) {
      final a = route.stops[i - 1].minute, b = route.stops[i].minute;
      if (minute <= b || i == route.stops.length - 1) return (i - 1, ((minute - a) / (b - a)).clamp(0.0, 1.0));
    }
    return (0, 0);
  }

  /// Where the bus is, and which way it points on the ground.
  ({Offset at, double heading}) place(double progress) {
    final (i, t) = _leg(progress);
    final p = _legs[i].getTangentForOffset(_legs[i].length * t)!;
    return (at: _seen(p.position), heading: math.atan2(p.vector.dy, p.vector.dx));
  }

  /// Short pieces of road between the bus and [stop], moved on by [flow].
  Path ahead(double progress, int stop, double flow) {
    final out = Path();
    final (from, t) = _leg(progress);
    const step = 26.0, dash = 13.0;
    var next = (flow % 1 - 1) * step;
    for (var i = from; i < stop; i++) {
      final leg = _legs[i];
      final begin = i == from ? leg.length * t + 34 : 0.0;
      for (; begin + next < leg.length; next += step) {
        if (next > -dash) out.addPath(leg.extractPath(begin + math.max(0, next), begin + next + dash), Offset.zero);
      }
      next -= leg.length - begin;
    }
    return out;
  }

  void _furnish(Dice d) {
    final free = <Rect>[for (var i = 0; i < stops.length; i++) sign(i).expandToInclude(shelter(i)).inflate(5)];
    final m = road.computeMetrics().first;
    for (var at = 0.0; at < m.length; at += 14) {
      free.add(Rect.fromCenter(center: _seen(m.getTangentForOffset(at)!.position), width: 50, height: 34));
    }
    bool put(Rect r) {
      if (free.any(r.overlaps)) return false;
      free.add(r);
      return true;
    }

    // Campus stands where the road begins.
    final side = _right(0) ? -1.0 : 1.0;
    for (final (kind, x, y, size) in [(_Kind.tower, .3, -16.0, 92.0), (_Kind.hall, .5, -20.0, 40.0), (_Kind.gulmohar, .68, -14.0, 66.0)]) {
      final at = Offset(stops.first.dx + side * width * x, stops.first.dy + y);
      things.add((kind: kind, at: at, size: size, seed: 3));
      free.add(Rect.fromLTRB(at.dx - size * .55, at.dy - size, at.dx + size * .55, at.dy + 4));
    }
    // And something worth the ride where it ends.
    final last = stops.last, far = _right(stops.length - 1) ? -1.0 : 1.0;
    if (route.id != 'r-lake') {
      final at = Offset(last.dx + far * width * .42, last.dy - 34);
      if (put(Rect.fromLTRB(at.dx - 46, at.dy - 52, at.dx + 60, at.dy + 4))) things.add((kind: _Kind.hall, at: at, size: 46, seed: 5));
    }
    // Water lies outside the bends, cut off by the edge of the picture.
    for (var i = 1; i < stops.length; i++) {
      if (route.id == 'r-lake' ? !const [2, 5].contains(i) && i != 3 : i != 2) continue;
      final big = route.id == 'r-lake';
      final r = Rect.fromCenter(center: Offset(_right(i) ? width * .02 : width * .99, stops[i].dy + 22), width: width * (big ? .52 : .36), height: big ? 84 : 54);
      final clear = Rect.fromCenter(center: r.center, width: r.width * .86, height: r.height * .8);
      if (free.any(clear.overlaps)) continue;
      ponds.add(r);
      free.add(r);
      if (big) things.add((kind: _Kind.boat, at: Offset(_right(i) ? r.right - 46 : r.left + 50, r.center.dy + 6), size: 30, seed: i));
    }
    for (var y = 24.0; y < length + 420; y += 21) {
      for (var k = 0; k < 7; k++) {
        final x = (d.unit() * 1.08 - .04) * width;
        // The further from campus, the more people live there.
        final built = d.unit() < .16 + .5 * (y / length).clamp(0, 1);
        final kind = built ? _Kind.house : (d.chance(.16) ? _Kind.gulmohar : (d.chance(.3) ? _Kind.bush : _Kind.tree));
        final size = switch (kind) { _Kind.house => 27.0 + d.next(9), _Kind.gulmohar => 54.0 + d.next(18), _Kind.bush => 11.0 + d.next(5), _ => 32.0 + d.next(20) };
        final half = switch (kind) { _Kind.house => size * .74, _Kind.gulmohar => size * .52, _Kind.bush => size, _ => size * .36 };
        if (put(Rect.fromLTRB(x - half, y - size, x + half, y + 5))) things.add((kind: kind, at: Offset(x, y), size: size, seed: d.next(90)));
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
      return Offset(col * width / 2.4 - 20 + (row.isOdd ? width * .16 : -width * .08) + (k.unit() - .5) * 46, row * deep - 50 + (k.unit() - .5) * 34);
    }

    const crops = [Color(0xFF86C06A), Color(0xFFE9C75F), Color(0xFF9CCB6E), Color(0xFF63A65C), Color(0xFFD9B36A), Color(0xFF7DB968), Color(0xFFB7D377)];
    final furrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    for (var r = 0; r < rows; r++) {
      for (var c = -1; c < 4; c++) {
        final field = Path()..addPolygon([corner(r, c), corner(r, c + 1), corner(r + 1, c + 1), corner(r + 1, c)], true);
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
        ..drawOval(Rect.fromLTWH(r.left + 8, r.top + 5, r.width - 16, r.height * .5), p..color = Color.lerp(tone.on(const Color(0xFF7CC6E6)), tone.low, .3)!);
      for (var i = 0; i < 4; i++) {
        final at = r.center + Offset((d.unit() - .5) * r.width * .7, (.05 + d.unit() * .28) * r.height);
        canvas
          ..drawOval(Rect.fromCenter(center: at, width: 13, height: 6), p..color = tone.on(const Color(0xFF4E9C58)))
          ..drawCircle(at - const Offset(0, 2), 2, p..color = tone.on(const Color(0xFFF6B7D0)));
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(1, _tilt)
      ..drawPath(road, line..strokeWidth = 50..color = tone.on(const Color(0xFFEBD8A6)))
      ..drawPath(road, line..strokeWidth = 40..color = tone.on(const Color(0xFFFFF4E2)))
      ..drawPath(road, line..strokeWidth = 36..color = tone.on(const Color(0xFF6B6478)));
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
      canvas.drawOval(Rect.fromCenter(center: Offset(s.center.dx, s.bottom), width: 44, height: 15), p..color = tone.on(const Color(0xFFD9CDBB)));
    }
    return rec.endRecording();
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.land, this.view, this.time, {required this.horizon, required this.stop, required this.rider, required this.onStop}) : super(repaint: Listenable.merge([view, time]));
  final _Country land;
  final _Moving view;
  final ValueNotifier<double> time;
  final double horizon;
  final int? stop;
  final Person? rider;
  final ValueChanged<int>? onStop;

  /// Every sign is a button for those who cannot see the road.
  @override
  SemanticsBuilderCallback? get semanticsBuilder => onStop == null
      ? null
      : (size) => [
            for (var i = 0; i < land.stops.length; i++)
              if (land.sign(i).expandToInclude(land.shelter(i)).inflate(8).shift(Offset(0, horizon - view.top)) case final box when box.top > horizon - 20 && box.bottom < size.height)
                CustomPainterSemantics(
                  rect: box,
                  properties: SemanticsProperties(button: true, selected: i == stop, label: '${land.route.stops[i].name} stop', textDirection: TextDirection.ltr, onTap: () => onStop!(i)),
                ),
          ];

  @override
  bool shouldRebuildSemantics(_RoadPainter old) => true;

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
      ..cubicTo(size.width * .3, horizon - 9, size.width * .62, horizon + 8, size.width, horizon - 6)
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
            ..shader = ui.Gradient.linear(Offset(0, horizon - 8), Offset(0, horizon + 70), [tone.haze(const Color(0xFF6FAE5F), .5).withValues(alpha: .85), tone.haze(const Color(0xFF6FAE5F), .5).withValues(alpha: 0)]))
      ..restore()
      ..translate(0, horizon - view.top);
    for (final o in land.things) {
      final y = o.at.dy - view.top;
      if (y < 0 || y > size.height - horizon + 90) continue;
      _standing(canvas, o.at, y, () => _thing(canvas, o, tone, t));
    }
    for (var i = 0; i < land.stops.length; i++) {
      final y = land.stops[i].dy - view.top;
      if (y > 0) _standing(canvas, land.shelter(i).bottomCenter, y, () => _shelter(canvas, i, tone, t));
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
      ..drawCircle(c, 74, Paint()..shader = ui.Gradient.radial(c, 74, [light.withValues(alpha: day ? .6 : .3), light.withValues(alpha: 0)]))
      ..drawCircle(c, 21, p..color = light);
    if (!day) canvas.drawCircle(c + const Offset(9, -6), 18, p..color = Color.lerp(tone.top, tone.middle, .3)!);
    final cloud = Color.lerp(tone.middle, const Color(0xFFFFFFFF), .75 - tone.night * .62)!.withValues(alpha: .85);
    paintCloud(canvas, Offset(size.width * .7 + math.sin(t * .021) * 26, horizon * .44), size.width * .24, cloud);
    paintCloud(canvas, Offset(size.width * .98 - math.sin(t * .016) * 20, horizon * .24), size.width * .3, cloud);
    final box = Size(size.width, horizon + 30);
    canvas
      ..drawPath(hillPath(box, horizon - 13, rise: 13, seed: 6), p..color = tone.haze(const Color(0xFF5B9C7F), .45))
      ..drawPath(hillPath(box, horizon - 3, rise: 8, seed: 8), p..color = tone.haze(const Color(0xFF4F9271), .2));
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
      ..scale(1, _tilt)
      ..drawPath(
          land.ahead(view.at, s, t * .8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 6.5
            ..color = const Color(0xFFFFC93C));
    final c = _Country._ground(land.stops[s]);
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
            ..color = const Color(0xFFFFC93C).withValues(alpha: (1 - wave) * .9))
      ..restore();
  }

  void _thing(Canvas canvas, _Thing o, SkyTone tone, double t) {
    switch (o.kind) {
      case _Kind.tree:
        const leaves = [Color(0xFF3F8A52), Color(0xFF55994A), Color(0xFF2F7A5A)];
        paintTree(canvas, o.at, o.size, tone, leaf: leaves[o.seed % 3], seed: o.seed);
      case _Kind.gulmohar:
        paintGulmohar(canvas, o.at, o.size, tone, time: t, seed: o.seed);
      case _Kind.bush:
        final p = Paint()..color = tone.on(const Color(0xFF3F8A52));
        canvas
          ..drawOval(Rect.fromLTWH(o.at.dx - o.size, o.at.dy - o.size * .9, o.size * 1.2, o.size * .95), p)
          ..drawOval(Rect.fromLTWH(o.at.dx - o.size * .3, o.at.dy - o.size * .72, o.size * 1.2, o.size * .76), p..color = tone.on(const Color(0xFF62A854)));
      case _Kind.house:
        _house(canvas, o, tone);
      case _Kind.tower:
        paintClockTower(canvas, o.at, o.size, tone, hour: land.hour);
      case _Kind.hall:
        paintBlock(canvas, Rect.fromLTWH(o.at.dx - o.size * .9, o.at.dy - o.size, o.size * 2.1, o.size), tone, Block(wall: o.seed == 3 ? const Color(0xFFF1B98C) : const Color(0xFFE79A86), floors: 2, bays: 5, arches: true), time: t);
      case _Kind.boat:
        final rock = math.sin(t * .9 + o.seed) * .05, p = Paint();
        canvas
          ..save()
          ..translate(o.at.dx + math.sin(t * .13 + o.seed) * 9, o.at.dy)
          ..rotate(rock)
          ..drawPath(Path()..addPolygon(const [Offset(-1, -5), Offset(-1, -33), Offset(-15, -7)], true), p..color = tone.on(const Color(0xFFFFF4E2)))
          ..drawPath(Path()..addPolygon(const [Offset(2, -6), Offset(2, -29), Offset(14, -8)], true), p..color = tone.on(o.seed.isEven ? const Color(0xFFE5391C) : const Color(0xFFF2B21E)))
          ..drawPath(Path()..addPolygon(const [Offset(-16, -5), Offset(17, -5), Offset(11, 2), Offset(-11, 2)], true), p..color = tone.on(const Color(0xFF9A5434)))
          ..restore();
    }
  }

  void _house(Canvas canvas, _Thing o, SkyTone tone) {
    const walls = [Color(0xFFFFE3B8), Color(0xFFF6B79A), Color(0xFFBFDDE8), Color(0xFFF7D5DF), Color(0xFFFFF4E2)];
    const roofs = [Color(0xFFC9553B), Color(0xFFB2473F), Color(0xFFD97B45), Color(0xFF7A6A8C)];
    final s = o.size, p = Paint();
    final wall = walls[o.seed % walls.length], roof = roofs[o.seed ~/ 5 % roofs.length];
    // The gable faces us, the long side runs back to the right.
    canvas
      ..save()
      ..translate(o.at.dx - s * .7, o.at.dy)
      ..drawRect(Rect.fromLTWH(s * .58, -s * .5, s * .8, s * .5), p..color = tone.on(Color.lerp(wall, const Color(0xFF5B4468), .26)!))
      ..drawPath(Path()..addPolygon([const Offset(0, 0), Offset(0, -s * .5), Offset(s * .29, -s * .9), Offset(s * .58, -s * .5), Offset(s * .58, 0)], true), p..color = tone.on(wall))
      ..drawPath(Path()..addPolygon([Offset(s * .27, -s * .97), Offset(s * 1.12, -s * .97), Offset(s * 1.44, -s * .46), Offset(s * .6, -s * .46)], true), p..color = tone.on(roof))
      ..drawPath(Path()..addPolygon([Offset(-s * .06, -s * .44), Offset(s * .27, -s * .97), Offset(s * .33, -s * .88), Offset(s * .03, -s * .4)], true), p..color = tone.on(Color.lerp(roof, const Color(0xFF241C30), .25)!));
    final lit = tone.night > .35 && o.seed % 4 != 0;
    final pane = lit ? const Color(0xFFFFD78A) : tone.on(const Color(0xFF6E94A8));
    canvas
      ..drawRect(Rect.fromLTWH(s * .2, -s * .3, s * .18, s * .3), p..color = tone.on(const Color(0xFF7A4A3A)))
      ..drawRect(Rect.fromLTWH(s * .74, -s * .36, s * .16, s * .18), p..color = pane)
      ..drawRect(Rect.fromLTWH(s * 1.04, -s * .36, s * .16, s * .18), p)
      ..restore();
  }

  void _shelter(Canvas canvas, int i, SkyTone tone, double t) {
    final r = land.shelter(i), on = i == stop;
    final p = Paint();
    final post = tone.on(const Color(0xFF4A4258));
    canvas
      ..drawRect(Rect.fromLTRB(r.left + 3, r.top + 7, r.right - 3, r.bottom - 7), p..color = tone.on(const Color(0xFFCFE6EE)).withValues(alpha: .75))
      ..drawRect(Rect.fromLTRB(r.left + 6, r.bottom - 9, r.right - 6, r.bottom - 6), p..color = tone.on(const Color(0xFFB56B3E)))
      ..drawRect(Rect.fromLTWH(r.left + 2, r.top + 5, 2.4, r.height - 4), p..color = post)
      ..drawRect(Rect.fromLTWH(r.right - 4.4, r.top + 5, 2.4, r.height - 4), p)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left - 3, r.top, r.width + 6, 8), const Radius.circular(3)), p..color = on ? const Color(0xFFFFC93C) : tone.on(const Color(0xFFDB3515)));
    if (tone.night > .3) {
      canvas.drawCircle(r.center, 26, Paint()..shader = ui.Gradient.radial(r.center, 26, [const Color(0xFFFFE2A0).withValues(alpha: .5 * tone.night), const Color(0x00FFE2A0)]));
    }
  }

  void _sign(Canvas canvas, int i, SkyTone tone) {
    final on = i == stop, p = Paint();
    final s = land.sign(i), name = land.names[i];
    final gone = land.route.stops[i].minute < view.at * land.route.minutes - .4;
    canvas.drawRRect(RRect.fromRectAndRadius(s.translate(0, 1.6), const Radius.circular(8)), p..color = const Color(0x40140F22));
    canvas.drawRRect(RRect.fromRectAndRadius(s, const Radius.circular(8)), p..color = on ? const Color(0xFFFFC93C) : tone.on(const Color(0xFFFFFBF2), .28).withValues(alpha: gone ? .72 : 1));
    name.paint(canvas, Offset(s.left + 9, s.center.dy - name.height / 2 + .5));
  }

  void _bus(Canvas canvas, Offset at, double heading, SkyTone tone) {
    paintBusFromAbove(canvas, at, heading, tone);
    final who = rider;
    if (who == null) return;
    final c = at - const Offset(0, 58);
    canvas
      ..drawPath(Path()..addPolygon([c + const Offset(-6, 15), c + const Offset(6, 15), c + const Offset(0, 25)], true), Paint()..color = Colors.white)
      ..drawCircle(c, 19, Paint()..color = Colors.white)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 16.5)))
      ..drawCircle(c, 16.5, Paint()..color = FaceAvatar.backs[stableHash(who.id) % FaceAvatar.backs.length])
      ..translate(c.dx - 16.5, c.dy - 16.5)
      ..scale(.33);
    paintFace(canvas, who.face, fine: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.land != land || old.horizon != horizon || old.stop != stop || old.rider != rider;
}

/// A campus bus on the ground at [at], pointing along [heading] (radians, on
/// the ground, a quarter turn is towards you). It is a real box, so it turns
/// smoothly through every bend.
void paintBusFromAbove(Canvas canvas, Offset at, double heading, SkyTone tone, {Color color = const Color(0xFFF2B21E), double size = 58}) {
  final long = size, wide = size * .4, tall = size * .42;
  final c = math.cos(heading), s = math.sin(heading);
  // A point on the bus: along it, across it, and up.
  Offset on(double x, double y, double z) => at + Offset(c * x - s * y, (s * x + c * y) * _tilt - z);
  Path quad(Offset a, Offset b, Offset c, Offset d) => Path()..addPolygon([a, b, c, d], true);
  final p = Paint();
  final l = long / 2, w = wide / 2;
  final glow = ((tone.night - .15) / .4).clamp(0.0, 1.0);

  canvas.drawPath(quad(on(-l - 2, -w - 3, 0), on(l + 2, -w - 3, 0), on(l + 2, w + 3, 0), on(-l - 2, w + 3, 0)).shift(const Offset(5, 3)), p..color = const Color(0xFF140F22).withValues(alpha: .28));
  if (glow > 0) {
    final from = on(l, 0, 0), to = on(l + size * 1.7, 0, 0);
    canvas.drawPath(quad(on(l, -w * .8, 2), on(l + size * 1.7, -w * 2.4, 0), on(l + size * 1.7, w * 2.4, 0), on(l, w * .8, 2)), Paint()..shader = ui.Gradient.linear(from, to, [const Color(0xFFFFEBAE).withValues(alpha: .6 * glow), const Color(0x00FFEBAE)]));
  }
  // Wheels peep out under the sides that face us.
  for (final x in [-l * .58, l * .58]) {
    for (final y in [-w + 2, w - 2]) {
      canvas.drawOval(Rect.fromCenter(center: on(x, y, 1.5), width: 4 + 7 * c.abs(), height: 9), p..color = tone.on(const Color(0xFF2A2433)));
    }
  }
  final body = tone.on(color), shade = tone.on(Color.lerp(color, const Color(0xFF8A3A12), .34)!);
  final cream = tone.on(const Color(0xFFFFF4E2));
  final glass = Color.lerp(tone.on(const Color(0xFF3B4C63)), const Color(0xFFFFE3A0), glow * .9)!;
  const low = 4.0;

  void side(Offset Function(double along, double up) face, Color wall, int panes, {bool front = false, bool back = false}) {
    canvas
      ..drawPath(quad(face(0, low), face(1, low), face(1, tall), face(0, tall)), p..color = wall)
      ..drawPath(quad(face(0, low + 4), face(1, low + 4), face(1, low + 8), face(0, low + 8)), p..color = cream);
    p.color = glass;
    final gap = panes == 1 ? .09 : .035;
    for (var i = 0; i < panes; i++) {
      final a = gap + i * (1 - gap) / panes, b = (i + 1) * (1 - gap) / panes;
      canvas.drawPath(quad(face(a, tall * .5), face(b, tall * .5), face(b, tall * .88), face(a, tall * .88)), p);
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
          ..color = cream)
    ..drawPath(roof, p..color = cream)
    ..drawPath(quad(on(-l + 5, -w + 4, tall), on(l - 6, -w + 4, tall), on(l - 6, w - 4, tall), on(-l + 5, w - 4, tall)), p..color = Color.lerp(cream, body, .28)!);
  for (final (x, y) in [(-l * .3, 4.5), (l * .4, 3.5)]) {
    canvas
      ..drawPath(quad(on(x - 7, y, tall), on(x + 7, y, tall), on(x + 7, y, tall + 3), on(x - 7, y, tall + 3)), p..color = tone.on(const Color(0xFFBFB3A8)))
      ..drawPath(quad(on(x - 7, -y, tall + 3), on(x + 7, -y, tall + 3), on(x + 7, y, tall + 3), on(x - 7, y, tall + 3)), p..color = tone.on(const Color(0xFFE8DED0)));
  }
}
