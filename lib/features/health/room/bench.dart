import 'dart:math' as math;

import '../../../core/core.dart';
import '../queue/waited.dart';
import 'room_plan.dart';
import 'token_paper.dart';

/// Everybody who sits on the bench. When a seat becomes free the others hop
/// along, as people on a bench do. Whoever comes new walks to their seat.
class Bench extends StatefulWidget {
  const Bench({
    super.key,
    required this.plan,
    required this.tone,
    required this.queue,
    required this.papers,
    required this.now,
    required this.called,
  });
  final RoomPlan plan;
  final SkyTone tone;
  final List<Visit> queue;
  final TokenBox papers;
  final DateTime now;

  /// The id of the visit that is in the room, if any. The others do not move up
  /// when it leaves the queue, but once the patient walks: see
  /// [BenchState.moveUp].
  final String? called;

  @override
  State<Bench> createState() => BenchState();
}

/// Public, so that the scene can ask [placeOf] somebody sat and say when to
/// [moveUp].
class BenchState extends State<Bench> with TickerProviderStateMixin {
  /// The ids of the visits in the queue, as they were at the last build.
  var _order = const <String>[];

  /// Where everybody sat last, as a share of the width, by visit.
  final _places = <String, double>{};

  /// The seat that has become free. Everybody behind it moves up as [_shift]
  /// runs.
  int? _gap;
  late final _shift = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))
    ..addStatusListener((s) => s == AnimationStatus.completed ? setState(() => _gap = null) : null);

  /// Visits on the way to their seat as [_walk] runs.
  var _new = const <Visit>[];
  late final _walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100))
    ..addStatusListener(
      (s) => s == AnimationStatus.completed ? setState(() => _new = const []) : null,
    );

  /// Where the patient of [visit] sits or last sat, as a share of the width. Null
  /// if they never had a seat. Whoever is called in gets up from there.
  double? placeOf(String visit) => _places[visit];

  /// Lets the others move up. The scene calls it when the patient who was called
  /// in has left their seat.
  void moveUp() {
    if (_gap != null) _shift.forward();
  }

  @override
  void initState() {
    super.initState();
    _order = [for (final v in widget.queue) v.id];
  }

  @override
  void didUpdateWidget(Bench oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = _order;
    _order = [for (final v in widget.queue) v.id];
    if (context.calm) {
      _gap = null;
      _new = const [];
      return;
    }
    final free = was.indexWhere((id) => !_order.contains(id));
    if (free >= 0) {
      _gap = free < _order.length ? free : null;
      _shift.value = 0;
      if (was[free] != widget.called) moveUp();
    }
    final fresh = [
      for (final v in widget.queue.take(RoomPlan.seats))
        if (!was.contains(v.id)) v,
    ];
    if (fresh.isNotEmpty) {
      _new = fresh;
      _walk.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shift.dispose();
    _walk.dispose();
    super.dispose();
  }

  /// How far the person on the [i]th seat has moved up, 0 to 1. They start one
  /// after the other.
  double _along(int i) => _gap == null || i < _gap!
      ? 1
      : Curves.easeInOutSine.transform((_shift.value * 1.5 - .14 * (i - _gap!)).clamp(0, 1));

  Offset _place(int i) {
    final k = _along(i), plan = widget.plan;
    return Offset.lerp(plan.slot(i + 1), plan.slot(i), k)! -
        Offset(0, math.sin(k * math.pi * 3).abs() * plan.person * .05);
  }

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people, plan = widget.plan, now = widget.now;
    final queue = widget.queue.take(RoomPlan.seats).toList();
    // The first person behind the head of the queue who has waited ten minutes
    // or more has nodded off.
    final sleeper = _gap == null
        ? [
            for (final v in queue.skip(1))
              if (waited(v, now) >= 10 && !_new.contains(v)) v,
          ].firstOrNull
        : null;
    return ClipRect(
      clipper: _Doorway(plan.opening),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: _shift,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, v) in queue.indexed)
                  if (!_new.contains(v))
                    SceneFigure(
                      people.byId(v.personId).face,
                      key: ValueKey(v.id),
                      at: _seat(v, i),
                      // SceneFigure walks to a new place unless its height changes
                      // too. This tiny change keeps them seated as they move up.
                      height: plan.person + _along(i) * .001,
                      seed: v.token * 7,
                      sitting: true,
                      asleep: v == sleeper,
                      tone: widget.tone,
                      held: widget.papers.of(v.token, next: i == 0),
                      label:
                          '${people.byId(v.personId).name}, token ${v.token}, ${waitedLine(v, now)}',
                      onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
                    ),
              ],
            ),
          ),
          if (sleeper != null)
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SnorePainter(
                    plan.slot(queue.indexOf(sleeper)) + Offset(plan.person * .2, -plan.person * .7),
                    Ambient.of(context),
                  ),
                ),
              ),
            ),
          if (_new.isNotEmpty)
            IgnorePointer(
              child: CustomPaint(
                painter: _ComingPainter(plan, widget.tone, _walk, [
                  for (final v in _new)
                    (
                      people.byId(v.personId).face,
                      plan.slot(queue.indexOf(v)).dx,
                      widget.papers.of(v.token, next: v == queue.first),
                    ),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Offset _seat(Visit v, int i) {
    final at = _place(i);
    _places[v.id] = at.dx / widget.plan.size.width;
    return at;
  }
}

/// People who come along the veranda and sit down.
class _ComingPainter extends CustomPainter {
  _ComingPainter(this.plan, this.tone, this.walk, this.who) : super(repaint: walk);
  final RoomPlan plan;
  final SkyTone tone;
  final Animation<double> walk;
  final List<(Face, double, void Function(Canvas))> who;

  @override
  void paint(Canvas canvas, Size size) {
    final h = plan.person, from = plan.opening.right + h * .4;
    final k = Curves.easeInOutSine.transform((walk.value / .86).clamp(0, 1));
    final down = ((walk.value - .86) / .14).clamp(0.0, 1.0),
        hop = math.sin(down * math.pi) * h * .06;
    for (final (face, x, held) in who) {
      down < .5
          ? paintFigure(
              canvas,
              Offset(from + (x - from) * k, plan.porch - hop),
              h,
              face,
              tone: tone,
              step: k * math.max(1, ((from - x) / (h * .24)).round()),
              held: held,
            )
          : paintFigure(
              canvas,
              Offset(x, plan.bench - hop),
              h,
              face,
              tone: tone,
              sitting: true,
              held: held,
            );
    }
  }

  @override
  bool shouldRepaint(_ComingPainter old) => old.plan != plan || old.tone != tone || old.who != who;
}

/// Three letters that rise over a sleeper and fade.
class _SnorePainter extends CustomPainter {
  _SnorePainter(this.from, this.time) : super(repaint: time);
  final Offset from;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final k = (time.value * .34 + i / 3) % 1, s = 2.6 + 3 * k;
      final at = from + Offset(k * 13 + math.sin(k * 7) * 2, -k * 25);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - s, at.dy - s)
          ..lineTo(at.dx + s, at.dy - s)
          ..lineTo(at.dx - s, at.dy + s)
          ..lineTo(at.dx + s, at.dy + s),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF4E2).withValues(alpha: math.sin(k * math.pi)),
      );
    }
  }

  @override
  bool shouldRepaint(_SnorePainter old) => old.from != from;
}

/// Cuts the bench off at the edges of the doorway.
class _Doorway extends CustomClipper<Rect> {
  const _Doorway(this.at);
  final Rect at;

  @override
  Rect getClip(Size size) => at;

  @override
  bool shouldReclip(_Doorway old) => old.at != at;
}
