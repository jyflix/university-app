import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../bus/bus_art.dart';
import 'country.dart';
import 'road_motion.dart';

/// The bus on its way through the country around Vanagiri, at the present
/// hour, with whoever is in it. It follows the trip: it leaves when the engine
/// is started, brakes when a stop comes near, and opens its door there.
class RoadScene extends StatefulWidget {
  const RoadScene({super.key, required this.route, required this.trip, required this.hour, required this.clear, this.queue = const [], this.onBoard});
  final BusRoute route;

  /// Compared by value, because stores change trips in place.
  final TripLook trip;
  final double hour;

  /// Where the headline ends.
  final double clear;

  /// Riders waiting beside the bus at the Bus Bay. Tapping one lets them on.
  final List<Person> queue;
  final ValueChanged<Person>? onBoard;

  @override
  State<RoadScene> createState() => _RoadSceneState();
}

/// The parts of a trip the picture shows.
typedef TripLook = ({TripStatus status, int leg, bool near, double progress, List<Face> riders});

TripLook lookOf(TransitStore transit, String routeId) {
  final t = transit.trip(routeId);
  return (status: t.status, leg: t.leg, near: t.legProgress >= 1, progress: t.legProgress, riders: [for (final id in t.onBoard) ?transit.campus.people.find(id)?.face]);
}

class _RoadSceneState extends State<RoadScene> with TickerProviderStateMixin {
  late final _motion = RoadMotion(this);
  final _country = Country();
  late BusArt _art = BusArt(widget.route.bus, widget.route.name);
  late final _names = _Names(widget.route);
  bool _placed = false;

  Trip get _trip => context.campus.transit.trip(widget.route.id);
  List<BusStop> get _stops => widget.route.stops;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_placed && !context.calm) return;
    _placed = true;
    _motion.place(widget.route, _trip, still: context.calm);
  }

  @override
  void didUpdateWidget(RoadScene old) {
    super.didUpdateWidget(old);
    if (old.route.id != widget.route.id) {
      _art.dispose();
      _art = BusArt(widget.route.bus, widget.route.name);
      return _motion.place(widget.route, _trip, still: context.calm);
    }
    final a = old.trip, b = widget.trip;
    if (a.status == b.status && a.leg == b.leg && a.near == b.near) return;
    if (context.calm) return _motion.place(widget.route, _trip, still: true);
    switch (b.status) {
      case TripStatus.running when a.status != TripStatus.running:
        _motion.start();
        Buzz.thud(context);
      case TripStatus.running when b.leg > a.leg:
        _motion.pullIn(_stops[b.leg], open: true);
      case TripStatus.running when b.near:
        _motion.pullIn(_stops[b.leg + 1]);
      case TripStatus.finished:
        _motion.pullIn(_stops.last, open: true, stays: true);
      default:
        _motion.place(widget.route, _trip, still: false);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _art.dispose();
    _names.dispose();
    super.dispose();
  }

  /// Near a stop the land already looks like it, in between are fields.
  Land get _land {
    final t = widget.trip;
    final from = landAt(_stops[t.leg].name);
    if (t.status != TripStatus.running) return from;
    if (t.progress < .3) return from;
    if (t.progress < .62) return Land.fields;
    return landAt(_stops[math.min(t.leg + 1, _stops.length - 1)].name);
  }

  @override
  Widget build(BuildContext context) {
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(widget.hour, dim: dim);
    final driver = context.campus.people.byId(widget.route.driverId);
    final time = Ambient.of(context);
    return LayoutBuilder(builder: (context, box) {
      final at = RoadLayout(box.biggest, widget.clear);
      return Stack(fit: StackFit.expand, children: [
        // Low in the sky it would sit right behind the headline.
        Sky(hour: widget.hour, dim: dim, sun: !(widget.hour > sunrise && widget.hour < 9.6 || widget.hour > 15.4 && widget.hour < 17.9), horizon: .6, peak: .06, clouds: 5, seed: 6),
        Semantics(
          image: true,
          label: _spoken,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RoadPainter(motion: _motion, country: _country, art: _art, names: _names, layout: at, tone: tone, hour: widget.hour, land: _land, driver: driver.face, riders: widget.trip.riders, parked: widget.trip.status == TripStatus.parked, time: time),
            ),
          ),
        ),
        if (widget.trip.status == TripStatus.parked)
          for (final (i, p) in widget.queue.take(2).toList().reversed.indexed)
            _Waiting(
              key: ValueKey(p.id),
              person: p,
              at: at.queue(widget.queue.length > 1 ? 1 - i : 0),
              height: at.k * 66,
              tone: tone,
              onTap: widget.onBoard == null ? null : () => widget.onBoard!(p),
            ),
      ]);
    });
  }

  String get _spoken => switch (widget.trip.status) {
        TripStatus.parked => '${widget.route.bus} stands at the Bus Bay with its door open',
        TripStatus.running when widget.trip.near => '${widget.route.bus} stands at ${_stops[widget.trip.leg + 1].name}',
        TripStatus.running => '${widget.route.bus} on the way to ${_stops[widget.trip.leg + 1].name}',
        TripStatus.finished => '${widget.route.bus} stands at ${_stops.last.name}, the end of the line',
      };
}

/// A rider beside the bus. Tapped, they step up to the door and are gone.
class _Waiting extends StatelessWidget {
  const _Waiting({super.key, required this.person, required this.at, required this.height, required this.tone, required this.onTap});
  final Person person;
  final Offset at;
  final double height;
  final SkyTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SceneFigure(person.face, at: at, height: height, seed: stableHash(person.id), tone: tone, onTap: onTap, label: '${person.name} waits. Let them on');
}

/// Where things stand in a scene of one size. Everything follows from the
/// size of the bus, which is as large as the room under the headline allows.
class RoadLayout {
  RoadLayout(this.size, this.clear)
      : k = math.min(size.width * .8 / busLength, (size.height - 36 - clear) * .76 / 104),
        near = size.height - 47;
  final Size size;

  /// Where the headline ends.
  final double clear;

  /// Pixels for one unit of the bus.
  final double k;

  /// The edge of the road on this side, and on the far side.
  final double near;
  double get road => near - 34 * k;

  /// Top left corner of the bus. Its nose leaves room for the sign ahead.
  Offset get bus => Offset(size.width * .755 - busLength * k, near - 7 * k - 100 * k);
  double get door => bus.dx + busDoor * k;
  double get sign => (size.width + bus.dx + busLength * k) / 2 + 2;

  /// Where people stand while they wait, nearest to the door first.
  Offset queue(int i) => Offset(sign - 12 * k + i * 23 * k, near + 10 * k + i * 3);
}

/// The names on the stop signs, broken into lines and laid out once.
class _Names {
  _Names(BusRoute route) {
    for (final s in route.stops) {
      _of[s.name] = TextPainter(
        text: TextSpan(text: s.name, style: T.style(14.5, 720, width: 88, height: 1.05).tint(const Color(0xFFFFFFFF))),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 3,
      )..layout(maxWidth: 74);
    }
  }
  final _of = <String, TextPainter>{};
  TextPainter operator [](String name) => _of[name]!;

  void dispose() {
    for (final p in _of.values) {
      p.dispose();
    }
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.motion, required this.country, required this.art, required this.names, required this.layout, required this.tone, required this.hour, required this.land, required this.driver, required this.riders, required this.parked, required this.time}) : super(repaint: Listenable.merge([motion, time]));
  final RoadMotion motion;
  final Country country;
  final BusArt art;
  final _Names names;
  final RoadLayout layout;
  final SkyTone tone;
  final double hour;
  final Land land;
  final Face driver;
  final List<Face> riders;
  final bool parked;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final m = motion, at = layout, k = at.k, t = time.value;
    final s = m.s * k;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    country
      ..paintBehind(canvas, size, tone, road: at.road, clear: at.clear, s: s, land: land, time: t, hour: hour)
      ..paintRoad(canvas, size, tone, road: at.road, near: at.near, s: s, paved: parked);

    final running = !parked || m.shudder > 0;
    final idle = running ? math.sin(t * 38) * .22 : 0.0;
    final shake = math.sin(m.shudder * 70) * m.shudder * 2.6;
    _exhaust(canvas, m, k, t, running);
    canvas
      ..save()
      ..translate(at.bus.dx + shake * k * .5, at.bus.dy)
      ..scale(k);
    art.paint(
      canvas,
      tone,
      BusState(
        turn: m.s / 91,
        door: Curves.easeInOut.transform(m.door),
        bounce: m.sink * 1.6 + idle + shake,
        pitch: m.pitch,
        lights: tone.night > .3,
        braking: m.braking || (!m.moving && !parked),
        blink: m.braking && t % .8 < .4,
        swing: math.sin(t * 2.2) * (.06 + m.v * .0016) + m.pitch * 9 + m.v * .0014,
      ),
      driver: driver,
      riders: riders,
      time: t,
    );
    canvas.restore();

    for (final sign in m.stops) {
      _sign(canvas, sign, at.sign + (sign.at * k - s), k, t);
    }
    if (!parked) country.paintNear(canvas, size, tone, near: at.near, s: s * 1.18, v: m.v);
    // A shower comes over every few minutes.
    final shower = (t % 170 - 78).abs();
    Country.paintRain(canvas, size, tone, t, ((14 - shower) / 5).clamp(0, 1), m.v);
    canvas.restore();
  }

  void _exhaust(Canvas canvas, RoadMotion m, double k, double t, bool running) {
    if (!running || m.v > 150) return;
    final p = Paint();
    for (var i = 0; i < 4; i++) {
      final age = (t * 1.1 + i / 4) % 1;
      canvas.drawCircle(layout.bus + Offset(-4 - age * 34 - m.v * .1, 84 - age * 13) * k, (2.5 + age * 9) * k, p..color = tone.on(const Color(0xFF8A8496)).withValues(alpha: .34 * (1 - age)));
    }
  }

  void _sign(Canvas canvas, Milestone sign, double x, double k, double t) {
    if (x < -90 || x > layout.size.width + 90) return;
    final foot = layout.near + 12;
    final words = names[sign.stop.name];
    final w = words.width + 20, h = words.height + 15;
    final top = layout.bus.dy - 8 * k;
    final p = Paint();
    canvas
      ..drawRRect(RRect.fromLTRBR(x - 2.6, top + 4, x + 2.6, foot, const Radius.circular(2)), p..color = tone.on(const Color(0xFF4B4260)))
      ..drawOval(Rect.fromCenter(center: Offset(x, foot), width: 20, height: 5), p..color = const Color(0xFF120C20).withValues(alpha: .25));
    final plate = RRect.fromRectAndRadius(Rect.fromLTWH(x - w / 2, top, w, h), const Radius.circular(9));
    canvas
      ..drawRRect(plate, p..color = const Color(0xFFFFF4E2))
      ..drawRRect(plate.deflate(2.6), p..color = Color.lerp(const Color(0xFF086A96), const Color(0xFF07304A), tone.night * .4)!);
    words.paint(canvas, Offset(x - words.width / 2, top + 7.5));
    if (tone.night > .3) {
      canvas.drawCircle(Offset(x, top + h / 2), w * .9, Paint()..shader = ui.Gradient.radial(Offset(x, top + h / 2), w * .9, [const Color(0x40FFE2A0), const Color(0x00FFE2A0)]));
    }
    if (parked) return;
    // Two people from the neighbourhood get on.
    for (final (i, wear, bag) in const [(0, Color(0xFFD65A9E), Color(0xFFE0A100)), (1, Color(0xFF1E9E86), null)]) {
      final go = Curves.easeInOut.transform(((sign.boarded - i * .22) / .78).clamp(0, 1));
      if (go >= 1) continue;
      final from = Offset(x - 19 * k + i * 40 * k, layout.near + (8 + i * 3) * k);
      final to = Offset(x - (layout.sign - layout.door), layout.near + 1 * k);
      final here = Offset.lerp(from, to, go)!;
      final fade = ((1 - go) / .16).clamp(0.0, 1.0);
      if (fade < 1) canvas.saveLayer(Rect.fromCircle(center: here, radius: 70 * k), Paint()..color = Colors.white.withValues(alpha: fade));
      paintWalker(canvas, here, 58 * k, tone, wear: wear, bag: bag, phase: go > 0 ? go * 6 : math.sin(t + i) * .05, right: false);
      if (fade < 1) canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.tone != tone || old.land != land || old.layout.size != layout.size || old.layout.k != layout.k || old.layout.clear != layout.clear || old.parked != parked || old.riders.length != riders.length || old.driver != driver || old.art != art;
}
