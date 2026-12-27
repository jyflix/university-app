import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'plan_layout.dart';
import 'plan_painter.dart';

/// The round: the campus lies in the dark, and the light of the torch follows
/// the finger. Holding it on a checkpoint tags that checkpoint.
class TorchWalk extends StatefulWidget {
  const TorchWalk({super.key, required this.clear, required this.patrol, required this.onTag});
  final double clear;
  final List<Checkpoint> patrol;
  final ValueChanged<Checkpoint> onTag;

  @override
  State<TorchWalk> createState() => _TorchWalkState();
}

class _TorchWalkState extends State<TorchWalk> with TickerProviderStateMixin {
  /// Where the light falls while a finger is down, otherwise null.
  final _finger = ValueNotifier<Offset?>(null);
  late final _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_held);
  late final _walk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );

  /// Where the guard's walk starts and ends, in pixels along the loop.
  double _from = 0, _to = 0;
  late int _on = _last;
  int? _over;
  PlanLayout? _plan;

  /// The number of the checkpoint tagged most recently, or 0 when none is.
  int get _last {
    var best = 0;
    DateTime? at;
    for (final (i, c) in widget.patrol.indexed) {
      if (c.taggedAt != null && (at == null || !c.taggedAt!.isBefore(at))) {
        at = c.taggedAt;
        best = i;
      }
    }
    return best;
  }

  @override
  void didUpdateWidget(TorchWalk old) {
    super.didUpdateWidget(old);
    final to = _last;
    if (to == _on || _plan == null) return;
    final plan = _plan!;
    _from = _here;
    _on = to;
    _to = plan.marks[to];
    // The short way round.
    if (_to - _from > plan.length / 2) _from += plan.length;
    if (_from - _to > plan.length / 2) _to += plan.length;
    context.calm ? _walk.value = 1 : _walk.forward(from: 0);
  }

  double get _here => _from + (_to - _from) * Curves.easeInOutSine.transform(_walk.value);

  @override
  void dispose() {
    _finger.dispose();
    _hold.dispose();
    _walk.dispose();
    super.dispose();
  }

  void _held(AnimationStatus s) {
    if (s != AnimationStatus.completed || _over == null) return;
    final c = widget.patrol[_over!];
    _hold.value = 0;
    if (c.taggedAt != null) return;
    Buzz.thud(context);
    widget.onTag(c);
  }

  void _light(Offset at) {
    _finger.value = at;
    final over = _plan!.stopNear(at);
    if (over == _over) return;
    _over = over;
    if (over != null && widget.patrol[over].taggedAt == null) {
      Buzz.tick(context);
      _hold.forward(from: 0);
    } else {
      _hold
        ..stop()
        ..value = 0;
    }
  }

  void _out(Offset _) {
    _finger.value = null;
    _over = null;
    if (_hold.isAnimating) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final night = SkyTone.at(hour).night;
    final next = widget.patrol.indexWhere((c) => c.taggedAt == null);
    final me = context.campus.people.persona(Role.security).face;
    return LayoutBuilder(
      builder: (context, box) {
        final plan = PlanLayout(box.biggest, widget.clear, [for (final c in widget.patrol) c.id]);
        if (_plan != plan) {
          _plan = plan;
          _walk.value = 1;
          _from = _to = plan.marks[_on];
        }
        return EagerDrag(
          catches: (at) => at.dy > widget.clear,
          onStart: _light,
          onMove: (d) => _light(d.localPosition),
          onEnd: _out,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: PlanPainter(_plan!, hour))),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _NightPainter(
                      plan: _plan!,
                      done: [for (final c in widget.patrol) c.taggedAt != null],
                      next: next,
                      face: me,
                      // By day the places still to come lie in shade, by night in the dark.
                      dark: .38 + .48 * night,
                      here: () => _here,
                      finger: _finger,
                      hold: _hold,
                      over: () => _over,
                      time: Ambient.of(context),
                      walk: _walk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NightPainter extends CustomPainter {
  _NightPainter({
    required this.plan,
    required this.done,
    required this.next,
    required this.face,
    required this.dark,
    required this.here,
    required this.finger,
    required this.hold,
    required this.over,
    required this.time,
    required this.walk,
  }) : super(repaint: Listenable.merge([finger, hold, time, walk]));
  final PlanLayout plan;
  final List<bool> done;
  final int next;
  final Face face;
  final double dark;
  final double Function() here;
  final ValueNotifier<Offset?> finger;
  final Animation<double> hold;
  final int? Function() over;
  final ValueNotifier<double> time;
  final Animation<double> walk;

  static const _night = Color(0xFF0F1035);

  bool get _all => next < 0;

  /// The dark is three flat layers on top of each other. Each one starts this
  /// many pixels outside the light, which gives it a soft edge.
  static const _steps = [0.0, 9.0, 20.0];

  /// The shape of each layer, with holes for the lights that stay on at the
  /// checkpoints that are done. It only changes with those, so it is not worked
  /// out again for every frame.
  late final _dark = [
    for (final grow in _steps)
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & plan.size),
        [
          for (final (i, on) in done.indexed)
            if (on)
              Path()..addOval(
                Rect.fromCircle(
                  center: plan.at(plan.stops[i]) - Offset(0, plan.unit * .4),
                  radius: plan.unit * .74 + grow * .7,
                ),
              ),
        ].fold(Path(), (all, one) => Path.combine(PathOperation.union, all, one)),
      ),
  ];

  /// The footprints on every stretch between two checkpoints that are both done,
  /// with how far along the loop each print lies.
  late final _tracks = [
    for (var i = 0; i < done.length - 1; i++)
      if (done[i] && done[i + 1]) _track(plan.marks[i], plan.marks[i + 1]),
    if (_all) _track(plan.marks.last, plan.length),
  ];

  ({double from, double to, Path all, List<(double, Path)> each}) _track(double from, double to) {
    final each = <(double, Path)>[], all = Path();
    for (var d = from + 9; d < to - 5; d += 8) {
      final at = plan.along(d);
      final side = Offset.fromDirection(-at.angle + math.pi / 2, each.length.isEven ? 2.9 : -2.9);
      final turned = Matrix4.translationValues(
        at.position.dx + side.dx,
        at.position.dy + side.dy,
        0,
      )..rotateZ(-at.angle);
      final print =
          (Path()
                ..addOval(Rect.fromCenter(center: const Offset(1, 0), width: 5, height: 3))
                ..addOval(Rect.fromCircle(center: const Offset(-2.8, 0), radius: 1.2)))
              .transform(turned.storage);
      each.add((d, print));
      all.addPath(print, Offset.zero);
    }
    return (from: from, to: to, all: all, each: each);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = here(), t = time.value;
    final feet = plan.along(s).position;
    final u = plan.unit;
    final walking = walk.value < 1;
    // With no finger down the torch idles towards what comes next.
    final hand = feet - Offset(-u * .3, u * .5);
    final Offset aim;
    if (finger.value case final f?) {
      aim = f;
    } else if (walking) {
      aim = plan.along(s + 46).position;
    } else {
      final goal = _all ? feet : plan.at(plan.stops[next]);
      final way = goal - feet;
      final reach = math.min(way.distance, 88.0);
      aim = way.distance < 1
          ? feet
          : feet + Offset.fromDirection(way.direction + math.sin(t * .7) * .12, reach);
    }
    final reach = u * 1.18;
    if (!_all) _darkness(canvas, size, hand, aim, reach);
    _prints(canvas, s);
    _pins(canvas, t);
    // Warm light, thickest near the lamp.
    if (!_all) {
      canvas.drawPath(
        plan.beam(hand, aim, reach * .92),
        Paint()
          ..shader = ui.Gradient.radial(hand, (aim - hand).distance + reach, [
            const Color(0x70FFD98A),
            const Color(0x1CFFD98A),
          ]),
      );
    }
    paintFigure(
      canvas,
      feet + const Offset(0, 2),
      u * 1.02,
      face,
      step: walking ? s / (u * .32) : 0,
      raise: .42,
      held: _torch,
    );
    _ring(canvas);
    // The top stays dark for the headline.
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, plan.clear + 38),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, plan.clear), Offset(0, plan.clear + 38), [
          _night.withValues(alpha: .9),
          _night.withValues(alpha: 0),
        ]),
    );
  }

  void _darkness(Canvas canvas, Size size, Offset hand, Offset aim, double reach) {
    final p = Paint()..color = _night.withValues(alpha: 1 - math.pow(1 - dark, 1 / 3).toDouble());
    for (final (i, grow) in _steps.indexed) {
      canvas
        ..save()
        // Everywhere but in the beam.
        ..clipPath(
          plan.beam(hand, aim, reach + grow)
            ..addRect(Offset.zero & size)
            ..fillType = PathFillType.evenOdd,
        )
        ..drawPath(_dark[i], p)
        ..restore();
    }
  }

  /// Paints the footprints. On the stretch where the guard is walking, only those
  /// behind the guard are shown.
  void _prints(Canvas canvas, double s) {
    final p = Paint()..color = _all ? const Color(0xFFB07A45) : const Color(0xFFFFE9B8);
    for (final track in _tracks) {
      if (walk.value == 1 || s <= track.from || s >= track.to) {
        canvas.drawPath(track.all, p);
        continue;
      }
      // The guard is still on this stretch: only the prints behind them.
      for (final (d, print) in track.each) {
        if (d < s - 5) canvas.drawPath(print, p);
      }
    }
  }

  void _pins(Canvas canvas, double t) {
    final p = Paint();
    for (final (i, id) in plan.stops.indexed) {
      final at = plan.at(id);
      if (done[i]) {
        canvas
          ..drawCircle(at, 7.5, p..color = const Color(0xFF1E9E6A))
          ..drawPath(
            Path()
              ..moveTo(at.dx - 3.2, at.dy + .2)
              ..lineTo(at.dx - .9, at.dy + 2.6)
              ..lineTo(at.dx + 3.6, at.dy - 2.4),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFFFFFFFF),
          );
        continue;
      }
      if (i == next) {
        final beat = (t * .7) % 1;
        canvas.drawCircle(
          at,
          7 + 17 * beat,
          p..color = const Color(0xFFFFC94A).withValues(alpha: .5 * (1 - beat)),
        );
      }
      canvas
        ..drawCircle(
          at,
          7.5,
          p..color = i == next ? const Color(0xFFFFC94A) : const Color(0xFFB9C2EE),
        )
        ..drawCircle(at, 4, p..color = const Color(0xFF1B1D4A));
    }
  }

  /// The ring that fills while the light is held on a checkpoint.
  void _ring(Canvas canvas) {
    final i = over();
    if (i == null || hold.value <= 0) return;
    final r = Rect.fromCircle(center: plan.at(plan.stops[i]), radius: 23);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(r, 0, math.pi * 2, false, p..color = const Color(0x66FFFFFF))
      ..drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * hold.value,
        false,
        p..color = const Color(0xFFFFFFFF),
      );
  }

  static void _torch(Canvas c) {
    c
      ..drawRRect(
        RRect.fromLTRBR(-8, -7, 18, 7, const Radius.circular(3)),
        Paint()..color = const Color(0xFF2C3340),
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(18, -8),
          Offset(30, -13),
          Offset(30, 13),
          Offset(18, 8),
        ], true),
        Paint()..color = const Color(0xFFF2B21E),
      );
  }

  @override
  bool shouldRepaint(_NightPainter old) =>
      old.plan != plan || old.dark != dark || old.next != next || old.done.join() != done.join();
}
