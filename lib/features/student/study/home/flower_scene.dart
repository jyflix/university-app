import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import '../course_look.dart';
import 'flower_painter.dart';
import 'forecast.dart';

/// Attendance as a plate in a botanist's notebook: one gulmohar, one petal per
/// course. Petals shorten and wilt as classes are missed. Tap one to hold it
/// up, flick it around to turn the flower.
class FlowerScene extends StatefulWidget {
  const FlowerScene({
    super.key,
    required this.forecast,
    required this.missed,
    required this.picked,
    required this.onPick,
    required this.clear,
  });
  final Forecast forecast;

  /// Classes missed in the forecast, following a finger on the ruler.
  final ValueNotifier<double> missed;

  /// Code of the course whose petal is held up, or null.
  final String? picked;
  final ValueChanged<String?> onPick;

  /// Where the headline ends, from the top of the scene.
  final double clear;

  @override
  State<FlowerScene> createState() => _FlowerSceneState();
}

class _FlowerSceneState extends State<FlowerScene> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _opens.round()),
  );
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  late final _spin = AnimationController.unbounded(vsync: this)..addListener(_notch);

  /// Fades out the labels and their pencil lines while the flower turns.
  late final _names = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  late List<double> _liftFrom = List.filled(FlowerPlan.petals, 0);
  bool _begun = false;
  double _grip = 0;
  int _slot = 0;

  static const _codes = TimetableStore.attended;

  /// How long the flower takes to open, and how much later each petal starts than
  /// the one before it, in milliseconds.
  static const _opens = 1000.0, _each = 70.0;

  /// How far the opening has come on the way from one moment to another, 0 to 1.
  /// The moments are given in milliseconds after its start.
  double _since(double from, double to) =>
      ((_open.value * _opens - from) / (to - from)).clamp(0.0, 1.0);

  /// How far the label of petal [i] is written: right behind its petal, so all
  /// of them can be read before the last one has settled.
  double _written(int i) =>
      Curves.easeInOut.transform(_since(180 + i * _each, 460 + i * _each) * _names.value);

  /// The scroll position of the page this scene lies on. The scene moves a little
  /// slower than the page.
  ScrollPosition? _page;

  /// How visible the label at [name] is, 0 to 1. It fades out before it would
  /// slide under the face and the bell at the top of the screen.
  double _clearOfBar(Rect name) {
    final page = _page;
    if (page == null || !page.hasPixels) return 1;
    return ((name.top - page.pixels * .58 - MediaQuery.paddingOf(context).top - 50) / 26).clamp(
      0.0,
      1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _page = Scrollable.maybeOf(context)?.position;
    if (_begun) return;
    _begun = true;
    context.calm ? _open.value = 1 : _open.forward();
  }

  @override
  void didUpdateWidget(FlowerScene old) {
    super.didUpdateWidget(old);
    if (old.picked == widget.picked) return;
    final t = Moves.spring.transform(_lift.value);
    _liftFrom = [
      for (final (i, c) in _codes.indexed)
        _liftFrom[i] + (_liftOf(c, old.picked) - _liftFrom[i]) * t,
    ];
    context.calm ? _lift.value = 1 : _lift.forward(from: 0);
  }

  @override
  void dispose() {
    _open.dispose();
    _lift.dispose();
    _spin.dispose();
    _names.dispose();
    super.dispose();
  }

  static double _liftOf(String code, String? picked) =>
      picked == null ? 0 : (picked == code ? 1 : -1);

  List<PetalState> _read() {
    final t = Moves.spring.transform(_lift.value);
    return [
      for (final (i, c) in _codes.indexed)
        PetalState(
          rate: widget.forecast.rate(c, widget.missed.value),
          before: widget.forecast.rate(c, 0),
          tone: context.hues.tone(context.campus.timetable.course(c).tone),
          lift: _liftFrom[i] + (_liftOf(c, widget.picked) - _liftFrom[i]) * t,
          open: Moves.spring.transform(_since(i * _each, 700 + i * _each)),
        ),
    ];
  }

  // Turning ---------------------------------------------------------------

  /// Gives a soft tick each time the petals pass on to the next slot.
  void _notch() {
    final slot = (_spin.value / FlowerPlan.step).round();
    if (slot == _slot) return;
    _slot = slot;
    if (mounted) Buzz.tick(context);
  }

  void _grab(Offset at, FlowerPlan plan) {
    _spin.stop();
    _names.animateBack(0, duration: context.motion(const Duration(milliseconds: 160)));
    _grip = (at - plan.center).direction;
  }

  void _turn(Offset at, FlowerPlan plan) {
    final a = (at - plan.center).direction;
    var by = a - _grip;
    if (by > math.pi) by -= 2 * math.pi;
    if (by < -math.pi) by += 2 * math.pi;
    _grip = a;
    _spin.value += by;
  }

  Future<void> _release(Offset at, Offset velocity, FlowerPlan plan) async {
    final arm = at - plan.center;
    final speed = arm.distance < 12
        ? 0.0
        : (arm.dx * velocity.dy - arm.dy * velocity.dx) / arm.distanceSquared;
    final glide = FrictionSimulation(.18, _spin.value, speed.clamp(-26, 26));
    final goal = (glide.finalX / FlowerPlan.step).round() * FlowerPlan.step;
    if (context.calm) {
      _spin.value = goal;
    } else {
      // Fast flicks coast into their slot, slow ones spring there.
      final coasts = speed.abs() > 5 && (goal - _spin.value).sign == speed.sign;
      await _spin
          .animateWith(
            coasts
                ? FrictionSimulation.through(_spin.value, goal, speed, speed.sign * .12)
                : SpringSimulation(
                    const SpringDescription(mass: 1, stiffness: 120, damping: 14),
                    _spin.value,
                    goal,
                    speed,
                  ),
          )
          .orCancel
          .catchError((_) {});
      if (!mounted || _spin.isAnimating) return;
      _spin.value = goal;
    }
    if (mounted) _names.animateTo(1, duration: context.motion(const Duration(milliseconds: 520)));
  }

  void _tap(Offset at, FlowerPlan plan) {
    final slot = plan.slotAt(at);
    if (slot == null || slot < 0) return widget.onPick(null);
    final code = _codes[(slot - (_spin.value / FlowerPlan.step).round()) % FlowerPlan.petals];
    Buzz.tick(context);
    widget.onPick(widget.picked == code ? null : code);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final look = NotebookLook.of(context);
      final scale = MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: box.maxHeight < 400 ? 1.08 : 1.2);
      final plan = FlowerPlan.fit(
        box.biggest,
        top: widget.clear + 6,
        foot: 20,
        best: _codes.map((c) => widget.forecast.rate(c, 0)).reduce(math.max),
      );
      final label = Size(scale.scale(72), 44);
      final words = [
        for (final c in _codes)
          (TextPainter(
            text: TextSpan(text: context.campus.timetable.course(c).nick, style: _Name.style),
            textDirection: TextDirection.ltr,
            textScaler: scale,
          )..layout()).width,
      ];
      Rect place(int i) =>
          plan.label((i + (_spin.value / FlowerPlan.step).round()) % FlowerPlan.petals, label);
      double shown(int i) => _written(i) * _clearOfBar(place(i));
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: SquaredPaper(look))),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) => _tap(d.localPosition, plan),
            onHorizontalDragStart: (d) => _grab(d.localPosition, plan),
            onHorizontalDragUpdate: (d) => _turn(d.localPosition, plan),
            onHorizontalDragEnd: (d) => _release(d.localPosition, d.velocity.pixelsPerSecond, plan),
            onHorizontalDragCancel: () =>
                _names.animateTo(1, duration: context.motion(const Duration(milliseconds: 520))),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: FlowerPainter(
                  plan: plan,
                  look: look,
                  read: _read,
                  spin: () => _spin.value,
                  leaders: shown,
                  time: Ambient.of(context),
                  moves: Listenable.merge([_open, _lift, _spin, _names, widget.missed, _page]),
                  labelBox: label,
                  words: words,
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([_names, _open, widget.missed, _page]),
            builder: (context, _) {
              final missed = widget.missed.value.round();
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: scale),
                child: Stack(
                  children: [
                    for (final (i, code) in _codes.indexed)
                      _name(context, code, plan, place(i), look, missed, shown: shown(i)),
                    Positioned.fromRect(
                      rect: Rect.fromCircle(center: plan.center, radius: plan.radius * .21),
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: _since(140, 340),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: RollingNumber(
                                (widget.forecast.overall(widget.missed.value.roundToDouble()) * 100)
                                    .round(),
                                suffix: '%',
                                style: T.figure.size(plan.radius * .19).tint(Hues.slipInk),
                                duration: const Duration(milliseconds: 320),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      );
    },
  );

  Widget _name(
    BuildContext context,
    String code,
    FlowerPlan plan,
    Rect at,
    NotebookLook look,
    int missed, {
    required double shown,
  }) {
    final after = widget.forecast.after(code, missed), toRight = at.center.dx > plan.center.dx;
    return Positioned.fromRect(
      // The label slides from the petal towards the margin as it appears.
      rect: at.translate((toRight ? -12 : 12) * (1 - shown), 0),
      child: IgnorePointer(
        ignoring: shown < .5,
        child: Opacity(
          opacity: shown * (widget.picked == null || widget.picked == code ? 1 : .55),
          child: _Name(
            course: context.campus.timetable.course(code),
            percent: (after.rate * 100).round(),
            under: after.rate < University.attendanceBar,
            toRight: toRight,
            picked: widget.picked == code,
            look: look,
            onTap: () => widget.onPick(widget.picked == code ? null : code),
          ),
        ),
      ),
    );
  }
}

/// A course name and its percentage, written beside its petal.
class _Name extends StatelessWidget {
  const _Name({
    required this.course,
    required this.percent,
    required this.under,
    required this.toRight,
    required this.picked,
    required this.look,
    required this.onTap,
  });
  final Course course;
  final int percent;
  final bool under;
  final bool toRight;
  final bool picked;
  final NotebookLook look;
  final VoidCallback onTap;

  static final style = T.small.weight(580).size(14);

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    give: .92,
    selected: picked,
    label:
        '${course.name}, $percent percent attended${under ? ', less than an exam asks for' : ''}',
    child: ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: toRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: toRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(course.nick, style: style.weight(picked ? 740 : 580).tint(look.pencil)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (under)
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(Icons.arrow_downward_rounded, size: 15, color: context.hues.bad),
                  ),
                RollingNumber(
                  percent,
                  suffix: '%',
                  style: T.figure.size(18).tint(under ? context.hues.bad : look.pencil),
                  duration: const Duration(milliseconds: 320),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
