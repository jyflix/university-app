import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'buildings.dart';
import 'pin.dart';
import 'plan_ink.dart';
import 'plan_painter.dart';

/// The campus as a technical drawing with a pin for every open job. It draws
/// itself when it opens. The camera flies to the building of [picked].
class Blueprint extends StatefulWidget {
  const Blueprint({
    super.key,
    required this.clear,
    required this.jobs,
    required this.next,
    required this.here,
    required this.picked,
    required this.onPick,
  });

  /// Where the headline ends, in pixels from the top.
  final double clear;
  final List<Job> jobs;

  /// Your own next job. A dotted line leads there from [here].
  final Job? next;

  /// The building you are in.
  final Place here;
  final Job? picked;

  /// Called with the job whose pin was tapped, or with null to show the whole
  /// campus again.
  final ValueChanged<Job?> onPick;

  @override
  State<Blueprint> createState() => _BlueprintState();
}

class _BlueprintState extends State<Blueprint> with TickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  PlanArt? _art;
  String _made = '';

  /// Where the flight goes from and to.
  PlanCamera? _from, _to;

  /// The job whose building the camera is at, or has just left.
  Job? _focus;

  /// Jobs that were finished while the plan was there. Their pins turn into a
  /// tick and leave.
  final _leaving = <Job>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.calm) {
      _draw.value = 1;
    } else if (_draw.value == 0) {
      _draw.forward();
    }
  }

  @override
  void didUpdateWidget(Blueprint old) {
    super.didUpdateWidget(old);
    // Compared by id, because the same job can come back as a new object.
    bool here(Job j) => widget.jobs.any((other) => other.id == j.id);
    _leaving.removeWhere(here);
    if (!context.calm) {
      _leaving.addAll([
        for (final j in old.jobs)
          if (!j.open && !here(j) && !_leaving.contains(j)) j,
      ]);
    }
    if (old.picked?.id == widget.picked?.id) return;
    final art = _art;
    if (art == null) return;
    _from = _camera;
    final to = widget.picked;
    if (to != null) _focus = to;
    _to = to == null
        ? art.sheet.whole
        : art.sheet.close(art.buildings[to.placeId] ?? art.buildings['admin']!);
    if (context.calm) {
      _fly.value = 1;
    } else {
      _fly.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _fly.dispose();
    _art?.dispose();
    super.dispose();
  }

  PlanCamera get _camera {
    final a = _from, b = _to;
    if (a == null || b == null) return _art!.sheet.whole;
    return PlanCamera.lerp(a, b, Moves.inOut.transform(_fly.value));
  }

  /// How close the camera is: 0 shows the whole campus, 1 a single building.
  double get _near {
    final whole = _from == null;
    if (whole) return 0;
    final t = Curves.easeInOut.transform(_fly.value);
    return ui.lerpDouble(_from!.zoom > 1.2 ? 1 : 0, _to!.zoom > 1.2 ? 1 : 0, t)!;
  }

  /// How many pins stand on every building.
  Map<String, int> get _pins {
    final pins = <String, int>{};
    for (final j in [...widget.jobs, ..._leaving]) {
      pins.update(j.placeId, (n) => n + 1, ifAbsent: () => 1);
    }
    return pins;
  }

  /// The part of the scene kept for the drawing.
  Rect _area(Size size) => Rect.fromLTRB(
    9,
    widget.clear + (size.height - widget.clear < 220 ? 20 : 10),
    size.width - 9,
    size.height - 27,
  );

  /// How much lower the drawing starts for pins at its upper edge. They stand
  /// on the roofs and would reach into the headline.
  double _lower(Rect area, Map<String, int> pins) {
    final sheet = PlanSheet(area);
    var most = 0.0;
    for (final p in University.places) {
      final n = pins[p.id];
      if (n == null) continue;
      final foot = sheet.roof(Building.of(p), n - 1, n, sheet.whole).dy;
      // The drawing keeps its lower edge, so a building further down moves
      // less.
      most = math.max(
        most,
        (widget.clear + 47 - foot) / (1 - ((foot - area.top) / area.height).clamp(0, .6)),
      );
    }
    return math.min(most, area.height * .3);
  }

  PlanArt _prepare(Rect area, Map<String, int> pins, PlanInk ink, String date, String count) {
    final key = '$area $date $count ${ink.hashCode} $pins';
    if (key != _made) {
      _made = key;
      _art?.dispose();
      _art = PlanArt(PlanSheet(area), ink, date: date, count: count, pins: pins);
      // The sheet may have moved while the camera was close.
      if (_to case final to?) {
        final focus = _focus;
        _to = to.zoom > 1.2 && focus != null
            ? _art!.sheet.close(_art!.buildings[focus.placeId] ?? _art!.buildings['admin']!)
            : _art!.sheet.whole;
      }
    }
    return _art!;
  }

  @override
  Widget build(BuildContext context) {
    final ink = PlanInk.of(context);
    final date = Fmt.date(context.watchNow()), count = '${widget.jobs.length} open';
    return LayoutBuilder(
      builder: (context, box) {
        final area = _area(box.biggest), pins = _pins;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: _lower(area, pins)),
          duration: context.motion(Moves.settle),
          curve: Moves.ease,
          builder: (context, lower, _) => _plan(
            _prepare(
              Rect.fromLTRB(area.left, area.top + lower, area.right, area.bottom),
              pins,
              ink,
              date,
              count,
            ),
            ink,
          ),
        );
      },
    );
  }

  Widget _plan(PlanArt art, PlanInk ink) {
    final time = Ambient.of(context);
    final next = widget.next;
    final route = next == null || next.placeId == widget.here.id
        ? null
        : art.sheet.walks.between(widget.here, University.place(next.placeId));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.picked == null ? null : () => widget.onPick(null),
      child: AnimatedBuilder(
        animation: Listenable.merge([_draw, _fly]),
        builder: (context, _) {
          final camera = _camera;
          final focus = _focus;
          final home = art.buildings[widget.here.id]!.size;
          // Beside the building, clear of its pins.
          final me = art.sheet.toScreen(
            art.sheet.walks.at(widget.here) + Offset(home.width / 2 + 8, 1),
            camera,
          );
          final arrived = Curves.easeOut.transform(((_draw.value - .8) / .2).clamp(0, 1));
          return Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _PlanPainter(
                    art,
                    camera,
                    _draw.value,
                    focus?.placeId,
                    focus == null ? null : art.buildings[focus.placeId]?.room(focus.place),
                    _near,
                  ),
                ),
              ),
              if (route != null)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoutePainter(route, art, camera, arrived, context.calm ? null : time),
                  ),
                ),
              if (route != null)
                Positioned(
                  left: me.dx - 14,
                  top: me.dy - 14,
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: arrived,
                      child: FaceAvatar.of(context.me, size: 28, ring: ink.mark),
                    ),
                  ),
                ),
              for (final (i, j) in [...widget.jobs, ..._leaving].indexed)
                _pin(art, camera, ink, j, i),
            ],
          );
        },
      ),
    );
  }

  Widget _pin(PlanArt art, PlanCamera camera, PlanInk ink, Job job, int index) {
    final b = art.buildings[job.placeId] ?? art.buildings['admin']!;
    // From afar the pins of a building stand side by side on its roof, sorted
    // by age so that they keep their places when one is taken. From close by,
    // each stands in its own room.
    final same = [
      for (final j in [...widget.jobs, ..._leaving])
        if (j.placeId == job.placeId) j,
    ]..sort((a, b) => a.raisedAt.compareTo(b.raisedAt));
    final middle = art.sheet.roof(b, 0, 1, camera),
        top = art.sheet.roof(b, same.indexOf(job), same.length, camera);
    final room = b.room(job.place);
    final door = room == null
        ? null
        : art.sheet.toScreen(art.sheet.walks.at(b.place) + room.center, camera) +
              const Offset(0, 12);
    final picked = widget.picked?.id == job.id;
    final gone = widget.picked != null && widget.picked!.placeId != job.placeId ? _near : 0.0;
    final snug = ui.lerpDouble((art.sheet.k * 1.25).clamp(.8, 1), 1, _near)!;
    return TweenAnimationBuilder<Offset>(
      key: ValueKey(job.id),
      // The others close the gap when one of them leaves.
      tween: Tween(end: top - middle),
      duration: context.motion(Moves.settle),
      curve: Moves.ease,
      builder: (context, slot, pin) {
        final roof = middle + slot, at = door == null ? roof : Offset.lerp(roof, door, _near)!;
        return Positioned(left: at.dx - 22, top: at.dy - 38, child: pin!);
      },
      child: Opacity(
        opacity: (1 - gone).clamp(0, 1),
        child: IgnorePointer(
          ignoring: gone > .5,
          child: Pin(
            job,
            ink: ink,
            drawn: _draw,
            order: index,
            flight: _fly,
            scale: snug,
            picked: picked,
            onTap: () {
              Buzz.tap(context);
              widget.onPick(picked ? null : job);
            },
            onGone: () => setState(() => _leaving.remove(job)),
          ),
        ),
      ),
    );
  }
}

class _PlanPainter extends CustomPainter {
  _PlanPainter(this.art, this.camera, this.drawn, this.focus, this.room, this.near);
  final PlanArt art;
  final PlanCamera camera;
  final double drawn;
  final String? focus;
  final Rect? room;
  final double near;

  @override
  void paint(Canvas canvas, Size size) {
    art.paint(canvas, size, camera, drawn: drawn, focus: focus, room: room, near: near);
    final cup = art.sheet.toScreen(
      Offset(art.sheet.size.width * .93, art.sheet.size.height * .7),
      camera,
    );
    paintCoffeeRing(canvas, cup, 31 * camera.zoom, art.ink);
  }

  @override
  bool shouldRepaint(_PlanPainter old) =>
      old.art != art ||
      old.camera.zoom != camera.zoom ||
      old.camera.middle != camera.middle ||
      old.drawn != drawn ||
      old.focus != focus ||
      old.near != near;
}

/// The dotted way to the next job. The dots move along it.
class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route, this.art, this.camera, this.shown, this.time) : super(repaint: time);
  final Path route;
  final PlanArt art;
  final PlanCamera camera;
  final double shown;

  /// Null keeps the dots still.
  final ValueNotifier<double>? time;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown == 0) return;
    final p = Paint()..color = art.ink.mark;
    final r = 1.9 * math.sqrt(camera.zoom);
    for (final m in route.computeMetrics()) {
      final end = m.length * shown;
      for (var d = ((time?.value ?? 0) * 7) % 7; d < end; d += 7) {
        canvas.drawCircle(art.sheet.toScreen(m.getTangentForOffset(d)!.position, camera), r, p);
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.route != route ||
      old.camera.zoom != camera.zoom ||
      old.camera.middle != camera.middle ||
      old.shown != shown ||
      old.art != art;
}
