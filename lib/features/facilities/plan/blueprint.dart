import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'glyphs.dart';
import 'plan_ink.dart';
import 'plan_painter.dart';

/// The campus as a technical drawing with a pin for every open job. It draws
/// itself when it opens. The camera flies to the building of [picked].
class Blueprint extends StatefulWidget {
  const Blueprint({super.key, required this.clear, required this.jobs, required this.next, required this.here, required this.picked, required this.onPick});

  /// Where the headline ends.
  final double clear;
  final List<Job> jobs;

  /// Your own next job. A dotted line leads there from [here].
  final Job? next;

  /// The building you are in.
  final Place here;
  final Job? picked;

  /// Called with null for the whole campus.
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

  /// The building the camera is at, or has just left.
  Job? _focus;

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
    if (old.picked?.id == widget.picked?.id) return;
    final art = _art;
    if (art == null) return;
    _from = _camera;
    final to = widget.picked;
    if (to != null) _focus = to;
    _to = to == null ? art.sheet.whole : art.sheet.close(art.buildings[to.placeId] ?? art.buildings['admin']!);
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

  /// How far the camera is from showing everything, 0 to 1.
  double get _near {
    final whole = _from == null;
    if (whole) return 0;
    final t = Curves.easeInOut.transform(_fly.value);
    return ui.lerpDouble(_from!.zoom > 1.2 ? 1 : 0, _to!.zoom > 1.2 ? 1 : 0, t)!;
  }

  PlanArt _prepare(Size size, PlanInk ink, String date, String count) {
    final area = Rect.fromLTRB(9, widget.clear + (size.height - widget.clear < 220 ? 20 : 10), size.width - 9, size.height - 27);
    final busy = {for (final j in widget.jobs) j.placeId};
    final key = '$area $date $count ${ink.hashCode} $busy';
    if (key != _made) {
      _made = key;
      _art?.dispose();
      _art = PlanArt(PlanSheet(area), ink, date: date, count: count, busy: busy);
      // The sheet may have moved while the camera was close.
      if (_to case final to?) {
        final focus = _focus;
        _to = to.zoom > 1.2 && focus != null ? _art!.sheet.close(_art!.buildings[focus.placeId] ?? _art!.buildings['admin']!) : _art!.sheet.whole;
      }
    }
    return _art!;
  }

  @override
  Widget build(BuildContext context) {
    final ink = PlanInk.of(context);
    final now = context.watchNow();
    final time = Ambient.of(context);
    return LayoutBuilder(builder: (context, box) {
      final art = _prepare(box.biggest, ink, Fmt.date(now), '${widget.jobs.length} open');
      final next = widget.next;
      final route = next == null || next.placeId == widget.here.id ? null : art.sheet.walks.between(widget.here, University.place(next.placeId));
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
            final me = art.sheet.toScreen(art.sheet.walks.at(widget.here) + Offset(home.width / 2 + 8, 1), camera);
            final arrived = Curves.easeOut.transform(((_draw.value - .8) / .2).clamp(0, 1));
            return Stack(fit: StackFit.expand, children: [
              RepaintBoundary(child: CustomPaint(painter: _PlanPainter(art, camera, _draw.value, focus?.placeId, focus == null ? null : art.buildings[focus.placeId]?.room(focus.place), _near))),
              if (route != null) RepaintBoundary(child: CustomPaint(painter: _RoutePainter(route, art, camera, arrived, context.calm ? null : time))),
              if (route != null) Positioned(left: me.dx - 14, top: me.dy - 14, child: IgnorePointer(child: Transform.scale(scale: arrived, child: FaceAvatar.of(context.me, size: 28, ring: ink.mark)))),
              for (final (i, j) in widget.jobs.indexed) _pin(art, camera, ink, time, j, i, ((_draw.value - .72 - i * .015) / .2).clamp(0.0, 1.0)),
            ]);
          },
        ),
      );
    });
  }

  Widget _pin(PlanArt art, PlanCamera camera, PlanInk ink, ValueNotifier<double> time, Job job, int index, double shown) {
    final b = art.buildings[job.placeId] ?? art.buildings['admin']!;
    final same = [for (final j in widget.jobs) if (j.placeId == job.placeId) j];
    final i = same.indexOf(job), n = math.min(3, same.length);
    // Together on the roof from afar; each at its own door from close by.
    final far = Offset((i % 3 - (n - 1) / 2) * (art.sheet.k < .8 ? 27 : 33), -4 - (i ~/ 3) * 30);
    final top = art.sheet.toScreen(art.sheet.walks.at(b.place) - Offset(0, b.size.height / 2), camera) + far;
    final room = b.room(job.place);
    final at = room == null ? top : Offset.lerp(top, art.sheet.toScreen(art.sheet.walks.at(b.place) + room.center, camera) + const Offset(0, 12), _near)!;
    final mine = job.assigneeId == context.me.id;
    final picked = widget.picked?.id == job.id;
    final gone = widget.picked != null && widget.picked!.placeId != job.placeId ? _near : 0.0;
    final snug = ui.lerpDouble((art.sheet.k * 1.25).clamp(.8, 1), 1, _near)!;
    return Positioned(
      left: at.dx - 22,
      top: at.dy - 38,
      child: Opacity(
        opacity: (1 - gone).clamp(0, 1),
        child: IgnorePointer(
          ignoring: gone > .5,
          child: Transform.translate(
            offset: Offset(0, -46 * (1 - Curves.bounceOut.transform(shown))),
            child: Opacity(
              opacity: math.min(1, shown * 3),
              child: Press(
                onTap: () {
                  Buzz.tap(context);
                  widget.onPick(picked ? null : job);
                },
                give: .86,
                selected: picked,
                label: '${job.title}, ${job.place}${job.urgent ? ', urgent' : ''}${mine ? ', yours' : ''}',
                child: Transform.scale(
                  scale: snug,
                  alignment: const Alignment(0, .73),
                  child: CustomPaint(size: const Size.square(44), painter: _PinPainter(job.kind, ink, mine ? ink.mark : (job.assigneeId == null ? ink.line : ink.soft), urgent: job.urgent, picked: picked, time: job.urgent && !context.calm ? time : null)),
                ),
              ),
            ),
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
    final cup = art.sheet.toScreen(Offset(art.sheet.size.width * .93, art.sheet.size.height * .7), camera);
    paintCoffeeRing(canvas, cup, 31 * camera.zoom, art.ink);
  }

  @override
  bool shouldRepaint(_PlanPainter old) => old.art != art || old.camera.zoom != camera.zoom || old.camera.middle != camera.middle || old.drawn != drawn || old.focus != focus || old.near != near;
}

/// The dotted way to the next job. The dots walk there.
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
  bool shouldRepaint(_RoutePainter old) => old.route != route || old.camera.zoom != camera.zoom || old.camera.middle != camera.middle || old.shown != shown || old.art != art;
}

/// A job: its shape, on a short needle stuck into the building.
class _PinPainter extends CustomPainter {
  _PinPainter(this.kind, this.ink, this.color, {required this.urgent, required this.picked, required this.time}) : super(repaint: time);
  final JobKind kind;
  final PlanInk ink;
  final Color color;
  final bool urgent, picked;
  final ValueNotifier<double>? time;

  @override
  void paint(Canvas canvas, Size size) {
    const foot = Offset(22, 38);
    final wave = ((time?.value ?? .35) * .8) % 1;
    if (urgent) {
      for (final w in [wave, (wave + .5) % 1]) {
        canvas.drawOval(Rect.fromCenter(center: foot, width: 12 + w * 34, height: 5 + w * 15), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFFFF8A6B).withValues(alpha: 1 - w));
      }
    }
    final needle = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas
      ..drawLine(const Offset(22, 26), foot, needle)
      ..drawCircle(foot, 2.6, Paint()..color = color);
    final hop = urgent ? math.max(0.0, math.sin(wave * math.pi * 2)) * 2.4 : 0.0;
    paintJobShape(canvas, Offset(22, 16 - hop), picked ? 31 : 26, kind, color: color, halo: ink.shade);
    if (urgent) {
      final c = Offset(34, 6 - hop);
      canvas
        ..drawCircle(c, 7.4, Paint()..color = ink.shade)
        ..drawCircle(c, 6, Paint()..color = const Color(0xFFFF8A6B))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c - const Offset(0, 1.2), width: 2, height: 5), const Radius.circular(1)), Paint()..color = Hues.slipInk)
        ..drawCircle(c + const Offset(0, 3), 1.1, Paint()..color = Hues.slipInk);
    }
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.kind != kind || old.color != color || old.picked != picked || old.urgent != urgent || old.ink != ink;
}
