import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../bus/bus_art.dart';
import 'at_the_bay.dart';
import 'country.dart';
import 'road_motion.dart';
import 'weather.dart';

/// The bus on its way through the country around Vanagiri, at the present
/// hour, with whoever is in it. It follows the trip: it leaves when the engine
/// is started, brakes when a stop comes near, and opens its door there.
class RoadScene extends StatefulWidget {
  const RoadScene({
    super.key,
    required this.route,
    required this.trip,
    required this.hour,
    required this.clear,
    this.queue = const [],
    this.onBoard,
    this.onHome,
  });
  final BusRoute route;

  /// A copy of what the scene needs, because the store changes a [Trip] in place
  /// and the old and the new one could not be compared.
  final TripLook trip;
  final double hour;

  /// Where the headline ends.
  final double clear;

  /// Riders waiting beside the bus at the Bus Bay. Tapping one lets them on.
  final List<Person> queue;
  final ValueChanged<Person>? onBoard;

  /// Called when the bus is back at the Bus Bay after a run.
  final VoidCallback? onHome;

  @override
  State<RoadScene> createState() => _RoadSceneState();
}

/// The parts of a trip that the scene shows. [near] means that the bus is due
/// at the next stop.
typedef TripLook = ({
  TripStatus status,
  int leg,
  bool near,
  double progress,
  bool rain,
  List<Face> riders,
});

/// What the trip of a route looks like at this moment.
TripLook lookOf(TransitStore transit, String routeId) {
  final t = transit.trip(routeId);
  return (
    status: t.status,
    leg: t.leg,
    near: t.legProgress >= 1,
    progress: t.legProgress,
    rain: t.status == TripStatus.running && t.delay > 0 && t.delayWhy.startsWith('Rain'),
    riders: [for (final id in t.onBoard) ?transit.campus.people.find(id)?.face],
  );
}

class _RoadSceneState extends State<RoadScene> with TickerProviderStateMixin {
  late final _motion = RoadMotion(this);
  final _country = Country();
  final _weather = Weather();
  late BusArt _art = BusArt(widget.route.bus, widget.route.name);
  late final _names = _Names(widget.route);
  bool _placed = false;

  /// Who stands at the Bus Bay: two of the queue, and whoever is climbing in.
  late var _waiting = [...widget.queue.take(2)];
  final _climbing = <String>{};

  /// The ids of those who joined the queue after the scene was opened.
  final _late = <String>{};

  /// Who was in the bus on its last stretch, until they have all got off.
  List<Face> _aboard = const [];
  late RoadLayout _layout;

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
    // The queue only moves up while the bus is parked. Whoever still waits when
    // it leaves is left behind.
    if (b.status == TripStatus.parked) _comeUp(back: a.status != TripStatus.parked);
    _motion.slow = b.rain;
    if (a.status == b.status && a.leg == b.leg && a.near == b.near) return;
    if (b.status == TripStatus.finished) _aboard = a.riders;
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
        _motion.pullIn(_stops.last, open: true, stays: true, takes: 1.6 + _off.length * .45);
      case TripStatus.parked when a.status == TripStatus.finished:
        // Far enough that the campus is off the screen at first and comes into
        // view from the side.
        _motion.goHome(
          _stops.first,
          after: math.max(620, _layout.size.width * 2 / _layout.k),
          onHome: () => mounted ? widget.onHome?.call() : null,
        );
      default:
        _motion.place(widget.route, _trip, still: false);
    }
  }

  /// The next in the queue take the places of those who got on. When the bus
  /// comes [back] they stand there already.
  void _comeUp({required bool back}) {
    final next = widget.queue.take(2).toList();
    if (back) _climbing.clear();
    for (final p in _waiting) {
      // Only those who got on walk to the door. The others are gone because the
      // bus does not leave soon.
      if (!back && !context.calm && widget.trip.riders.contains(p.face)) _climbing.add(p.id);
    }
    if (!back) {
      _late.addAll([
        for (final p in next)
          if (!_waiting.contains(p)) p.id,
      ]);
    }
    _waiting = [
      for (final p in _waiting)
        if (_climbing.contains(p.id)) p,
      ...next,
    ];
  }

  /// The faces that are seen getting off at the end of the line.
  List<Face> get _off => _aboard.take(5).toList();

  @override
  void dispose() {
    _motion.dispose();
    _art.dispose();
    _names.dispose();
    super.dispose();
  }

  /// The land beside the road: near a stop it suits that stop, in between there
  /// are fields.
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
    final trip = widget.trip;
    return LayoutBuilder(
      builder: (context, box) {
        final at = _layout = RoadLayout(box.biggest, widget.clear);
        return Stack(
          fit: StackFit.expand,
          children: [
            // The sun is left out while it is low, where it would stand right
            // behind the headline.
            Sky(
              hour: widget.hour,
              dim: dim,
              sun:
                  !(widget.hour > sunrise && widget.hour < 9.6 ||
                      widget.hour > 15.4 && widget.hour < 17.9),
              horizon: .6,
              peak: .06,
              clouds: 5,
              seed: 6,
            ),
            Semantics(
              image: true,
              label: _spoken,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RoadPainter(
                    motion: _motion,
                    country: _country,
                    weather: _weather,
                    art: _art,
                    names: _names,
                    layout: at,
                    tone: tone,
                    hour: widget.hour,
                    land: _land,
                    driver: driver.face,
                    // Whoever is on the step is not in a window yet.
                    riders: trip.status == TripStatus.finished
                        ? _aboard
                        : trip.riders
                              .take(math.max(0, trip.riders.length - _climbing.length))
                              .toList(),
                    off: trip.status == TripStatus.finished ? _off : const [],
                    parked: trip.status == TripStatus.parked,
                    rain: trip.rain,
                    still: context.calm,
                    last: _stops.last,
                    time: time,
                  ),
                ),
              ),
            ),
            // The people at the Bus Bay move out of the picture together with it.
            ListenableBuilder(
              listenable: _motion,
              builder: (context, queue) {
                final bay = _motion.bay;
                final dx = bay == null ? double.infinity : (bay - _motion.s) * at.k;
                return dx.abs() > box.maxWidth
                    ? const SizedBox()
                    : Transform.translate(offset: Offset(dx, 0), child: queue);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final p in _waiting.reversed)
                    AtTheBay(
                      p,
                      key: ValueKey(p.id),
                      at: at.queue(
                        _waiting.where((q) => !_climbing.contains(q.id)).toList().indexOf(p),
                      ),
                      door: at.step,
                      height: at.k * 66,
                      tone: tone,
                      late: _late.contains(p.id),
                      boards: _climbing.contains(p.id),
                      onIn: () => setState(() {
                        _climbing.remove(p.id);
                        _waiting = [
                          for (final q in _waiting)
                            if (q != p) q,
                        ];
                      }),
                      onTap: widget.onBoard == null || trip.status != TripStatus.parked
                          ? null
                          : () => widget.onBoard!(p),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String get _spoken => switch (widget.trip.status) {
    TripStatus.parked => '${widget.route.bus} stands at the Bus Bay with its door open',
    TripStatus.running when widget.trip.near =>
      '${widget.route.bus} stands at ${_stops[widget.trip.leg + 1].name}',
    TripStatus.running =>
      '${widget.route.bus} on the way to ${_stops[widget.trip.leg + 1].name}${widget.trip.rain ? ', in the rain' : ''}',
    TripStatus.finished => '${widget.route.bus} stands at ${_stops.last.name}, the end of the line',
  };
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

  /// Top left corner of the bus. There is room for the sign in front of it.
  Offset get bus => Offset(size.width * .755 - busLength * k, near - 7 * k - 100 * k);
  double get door => bus.dx + busDoor * k;
  double get sign => (size.width + bus.dx + busLength * k) / 2 + 2;

  /// Where people stand while they wait, nearest to the door first. They
  /// stand a finger apart, on both sides of the sign.
  Offset queue(int i) => Offset(
    sign - 2 + (i - .5) * math.min((sign - bus.dx - busLength * k) * 1.04, 40 * k),
    near + 10 * k + i * 3,
  );

  /// The spot on the ground in front of the door.
  Offset get step => Offset(door, near + 1 * k);
}

/// The names on the stop signs, broken into lines and laid out once.
class _Names {
  _Names(BusRoute route) {
    for (final s in route.stops) {
      _of[s.name] = TextPainter(
        text: TextSpan(
          text: s.name,
          style: T.style(14.5, 720, width: 88, height: 1.05).tint(const Color(0xFFFFFFFF)),
        ),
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
  _RoadPainter({
    required this.motion,
    required this.country,
    required this.weather,
    required this.art,
    required this.names,
    required this.layout,
    required this.tone,
    required this.hour,
    required this.land,
    required this.driver,
    required this.riders,
    required this.off,
    required this.parked,
    required this.rain,
    required this.still,
    required this.last,
    required this.time,
  }) : super(repaint: Listenable.merge([motion, time]));
  final RoadMotion motion;
  final Country country;
  final Weather weather;
  final BusArt art;
  final _Names names;
  final RoadLayout layout;
  final SkyTone tone;
  final double hour;
  final Land land;
  final Face driver;
  final List<Face> riders;

  /// Who gets off at the [last] stop.
  final List<Face> off;
  final bool parked;
  final bool rain;
  final bool still;
  final BusStop last;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final m = motion, at = layout, k = at.k, t = time.value;
    final s = m.s * k;
    weather.step(t, wet: rain, showers: !parked, still: still);
    final light = weather.light(tone);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    weather.paintSky(
      canvas,
      size,
      tone,
      clear: at.clear,
      horizon: Country.horizonOf(size, at.road),
    );
    // The ground is paved where people wait: a short stretch at a stop, a long
    // one at the Bus Bay.
    final paved = [
      for (final (x, back) in m.stops.map(
        (sign) => (at.sign + sign.at * k - s, sign.at == m.bay ? 480 : 46),
      ))
        (x - back * k, x + 50 * k),
    ];
    country
      ..paintBehind(
        canvas,
        size,
        light,
        road: at.road,
        clear: at.clear,
        s: s,
        home: m.bay == null ? null : m.bay! * k,
        land: land,
        time: t,
        hour: hour,
      )
      ..paintRoad(canvas, size, light, road: at.road, near: at.near, s: s, v: m.v, paved: paved);

    final running = !parked || m.moving || m.shudder > 0;
    final idle = running ? math.sin(t * 38) * .22 : 0.0;
    final shake = math.sin(m.shudder * 70) * m.shudder * 2.6;
    _exhaust(canvas, light, m, k, t, running);
    // At the end of the line they leave one after the other, from the front.
    final empty = off.isEmpty || m.sign?.stop != last
        ? 0
        : (m.sign!.through * (off.length + 1)).floor();
    canvas
      ..save()
      ..translate(at.bus.dx + shake * k * .5, at.bus.dy)
      ..scale(k);
    art.paint(
      canvas,
      light,
      BusState(
        turn: m.s / 91,
        door: Curves.easeInOut.transform(m.door),
        bounce: m.sink * 1.6 + idle + shake,
        pitch: m.pitch,
        lights: tone.night > .3 || weather.rain > .4,
        braking: m.braking || (!m.moving && !parked),
        blink: m.braking && t % .8 < .4,
        swing: math.sin(t * 2.2) * (.06 + m.v * .0016) + m.pitch * 9 + m.v * .0014,
      ),
      driver: driver,
      riders: [
        for (final (i, face) in riders.indexed)
          i < empty || off.isNotEmpty && empty >= off.length ? null : face,
      ],
      time: t,
    );
    canvas.restore();
    if (weather.rain > .3 && m.v > 40) _spray(canvas, light, m, k, t);

    for (final sign in m.stops) {
      _sign(canvas, light, sign, at.sign + (sign.at * k - s), k, t);
    }
    weather.paintRain(canvas, size, light, t, road: at.road, near: at.near, s: s, v: m.v);
    canvas.restore();
  }

  void _exhaust(Canvas canvas, SkyTone tone, RoadMotion m, double k, double t, bool running) {
    if (!running || m.v > 150) return;
    final p = Paint();
    for (var i = 0; i < 4; i++) {
      final age = (t * 1.1 + i / 4) % 1;
      canvas.drawCircle(
        layout.bus + Offset(-4 - age * 34 - m.v * .1, 84 - age * 13) * k,
        (2.5 + age * 9) * k,
        p..color = tone.on(const Color(0xFF8A8496)).withValues(alpha: .34 * (1 - age)),
      );
    }
  }

  /// The water that the wheels throw up in the rain.
  void _spray(Canvas canvas, SkyTone tone, RoadMotion m, double k, double t) {
    final p = Paint();
    for (final wheel in const [48.0, 176.0]) {
      for (var i = 0; i < 5; i++) {
        final age = (t * 2.3 + i / 5) % 1;
        final d = Dice(i * 5 + wheel.round());
        final far = age * (16 + d.unit() * 16) * m.v / RoadMotion.cruise,
            high = math.sin(age * math.pi) * (5 + d.unit() * 9);
        canvas.drawCircle(
          layout.bus + Offset(wheel - 13 - far, 99 - high) * k,
          (1 + d.unit() * 1.3) * k,
          p..color = Color.lerp(tone.low, Colors.white, .6)!.withValues(alpha: .7 * (1 - age)),
        );
      }
    }
  }

  void _sign(Canvas canvas, SkyTone tone, Milestone sign, double x, double k, double t) {
    if (x < -90 || x > layout.size.width + 90) return;
    final foot = layout.near + 12;
    final words = names[sign.stop.name];
    final w = words.width + 20, h = words.height + 15;
    final top = layout.bus.dy - 8 * k;
    final p = Paint();
    canvas
      ..drawRRect(
        RRect.fromLTRBR(x - 2.6, top + 4, x + 2.6, foot, const Radius.circular(2)),
        p..color = tone.on(const Color(0xFF4B4260)),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(x, foot), width: 20, height: 5),
        p..color = const Color(0xFF120C20).withValues(alpha: .25),
      );
    final plate = RRect.fromRectAndRadius(
      Rect.fromLTWH(x - w / 2, top, w, h),
      const Radius.circular(9),
    );
    canvas
      ..drawRRect(plate, p..color = const Color(0xFFFFF4E2))
      ..drawRRect(
        plate.deflate(2.6),
        p..color = Color.lerp(const Color(0xFF086A96), const Color(0xFF07304A), tone.night * .4)!,
      );
    words.paint(canvas, Offset(x - words.width / 2, top + 7.5));
    if (tone.night > .3) {
      canvas.drawCircle(
        Offset(x, top + h / 2),
        w * .9,
        Paint()
          ..shader = ui.Gradient.radial(Offset(x, top + h / 2), w * .9, [
            const Color(0x40FFE2A0),
            const Color(0x00FFE2A0),
          ]),
      );
    }
    final door = Offset(x - (layout.sign - layout.door), layout.near + 1 * k);
    if (sign.stop == last) {
      // At the end of the line everybody steps down and walks off to the right.
      for (final (i, face) in off.indexed) {
        final go = sign.through * (off.length + 1) - i;
        if (go <= 0 || go >= 2.6) continue;
        final here = door + Offset(go * 74 * k, math.min(1, go * 2) * (9 + i % 3 * 3) * k);
        _faint(
          canvas,
          here,
          k,
          (go / .22).clamp(0, 1),
          () => paintFigure(canvas, here, 60 * k, face, tone: tone, step: go * 3.4),
        );
      }
      return;
    }
    if (sign.at == motion.bay) return;
    // At every other stop two strangers get on. They are only scenery.
    for (final (i, wear, bag) in const [
      (0, Color(0xFFD65A9E), Color(0xFFE0A100)),
      (1, Color(0xFF1E9E86), null),
    ]) {
      final go = Curves.easeInOut.transform(((sign.through - i * .22) / .78).clamp(0, 1));
      if (go >= 1) continue;
      final here = Offset.lerp(
        Offset(x - 19 * k + i * 40 * k, layout.near + (8 + i * 3) * k),
        door,
        go,
      )!;
      _faint(
        canvas,
        here,
        k,
        ((1 - go) / .16).clamp(0, 1),
        () => paintWalker(
          canvas,
          here,
          58 * k,
          tone,
          wear: wear,
          bag: bag,
          phase: go > 0 ? go * 6 : math.sin(t + i) * .05,
          right: false,
        ),
      );
    }
  }

  /// Paints a [figure] that fades in or out as it passes through the door.
  static void _faint(Canvas canvas, Offset at, double k, double alpha, VoidCallback figure) {
    if (alpha < 1) {
      canvas.saveLayer(
        Rect.fromCircle(center: at, radius: 72 * k),
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
    figure();
    if (alpha < 1) canvas.restore();
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.tone != tone ||
      old.land != land ||
      old.layout.size != layout.size ||
      old.layout.k != layout.k ||
      old.layout.clear != layout.clear ||
      old.parked != parked ||
      old.rain != rain ||
      old.still != still ||
      old.riders.length != riders.length ||
      old.off.length != off.length ||
      old.driver != driver ||
      old.art != art;
}
