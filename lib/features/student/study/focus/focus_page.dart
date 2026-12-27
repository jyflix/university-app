import 'dart:async';

import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../course_look.dart';
import 'focus_dial.dart';
import 'focus_scene.dart';
import 'grove_page.dart';
import 'seed.dart';
import 'tree.dart';

enum _Phase { choosing, growing, grown }

/// Work without the phone. Choose a course and a time, press a seed into the
/// ground, and a tree grows for exactly that long. The campus clock measures
/// it, and the grove remembers it, so it goes on while the app is closed.
class FocusPage extends StatefulWidget {
  const FocusPage({super.key});

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with TickerProviderStateMixin {
  _Phase _phase = _Phase.choosing;
  int _minutes = 25;
  late String _code =
      context.campus.timetable
          .nowOrNext(context.me.section!, context.campus.clock.now)
          ?.course
          .code ??
      TimetableStore.attended.first;

  /// The courses to choose from. The one that is chosen when the page opens comes
  /// first.
  late final _courses = [
    context.campus.timetable.course(_code),
    for (final c in TimetableStore.courses.take(7))
      if (c.code != _code) c,
  ];
  DateTime? _since;
  Timer? _tick;

  /// The moment after the seed is in the ground: the dial goes up and shines
  /// on as the sun, the hole closes, the first leaves come out.
  late final _sown = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));
  late final _flight = CurvedAnimation(
    parent: _sown,
    curve: const Interval(0, .72, curve: Curves.easeInOutCubic),
  );

  /// Whether the dial has reached its place in the sky. From then on [Sky] draws
  /// the sun.
  bool _up = false;

  /// How far the tree on the screen has grown, 0 to 1. It follows the campus
  /// clock, or runs ahead to the end when the wait is skipped.
  late final _growth = AnimationController(vsync: this);
  bool _skipping = false;
  final _field = GlobalKey();

  @override
  void initState() {
    super.initState();
    // A tree may still be growing from an earlier visit. Then the page goes on
    // with it.
    if (context.campus.grove.growing case (final minutes, final from, final code)?) {
      _minutes = minutes;
      _code = code;
      _since = from;
      _phase = _Phase.growing;
      _sown.value = 1;
      _up = true;
      _growth.value = 1 - _left.inMilliseconds / Duration(minutes: minutes).inMilliseconds;
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _follow());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _flight.dispose();
    _sown.dispose();
    _growth.dispose();
    super.dispose();
  }

  Duration get _left {
    final since = _since;
    if (since == null) return Duration(minutes: _minutes);
    final left = Duration(minutes: _minutes) - context.campus.clock.now.difference(since);
    return left.isNegative ? Duration.zero : left;
  }

  void _plant() {
    context.campus.grove.begin(_minutes, _code);
    _since = context.campus.clock.now;
    setState(() => _phase = _Phase.growing);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _follow());
    if (context.calm) {
      _sown.value = 1;
      _up = true;
    } else {
      _sown.forward().orCancel.then((_) => setState(() => _up = true), onError: (_) {});
    }
  }

  void _follow() {
    if (!mounted || _phase != _Phase.growing || _skipping) return;
    final left = _left;
    final whole = Duration(minutes: _minutes);
    if (left == Duration.zero) return _finish();
    final to = 1 - left.inMilliseconds / whole.inMilliseconds;
    context.calm ? _growth.value = to : _growth.animateTo(to, duration: const Duration(seconds: 1));
    setState(() {});
  }

  Future<void> _skip() async {
    setState(() => _skipping = true);
    if (!context.calm) {
      await _growth
          .animateTo(1, duration: const Duration(milliseconds: 4200), curve: Curves.easeInOutSine)
          .orCancel
          .catchError((_) {});
    }
    if (mounted) _finish();
  }

  void _finish() {
    if (_phase != _Phase.growing) return;
    _tick?.cancel();
    _growth.value = 1;
    context.campus.grove.finish();
    Buzz.thud(context);
    setState(() => _phase = _Phase.grown);
    if (_field.currentContext?.findRenderObject() case final RenderBox box) {
      final plan = FocusPlan(box.size, clear: 0);
      PetalBurst.fire(
        context,
        petalsOf(Hues.toneSolid(context.campus.timetable.course(_code).tone)),
        at: box.localToGlobal(plan.base - Offset(0, plan.tall(_minutes) * .74)),
        count: 34,
      );
    }
  }

  Future<void> _leave() async {
    final go = await confirm(
      context,
      title: 'Stop growing this tree?',
      line: 'It has ${_clock(_left)} to go. If you stop now, nothing is planted.',
      yes: 'Stop',
      no: 'Keep growing',
    );
    if (!go || !mounted) return;
    context.campus.grove.giveUp();
    Navigator.of(context).pop();
  }

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(hour, dim: dim);
    final pad = MediaQuery.paddingOf(context);
    final course = context.campus.timetable.course(_code);
    final color = Hues.toneSolid(course.tone);
    final top = pad.top + 62;
    return PopScope(
      canPop: _phase != _Phase.growing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(onDark: tone.darkSky),
        child: Material(
          child: LayoutBuilder(
            builder: (context, box) {
              final plan = FocusPlan(
                box.biggest,
                clear: top + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15).scale(74),
              );
              final flight = _phase == _Phase.growing && !_up ? DialFlight(plan, tone, hour) : null;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Sky(
                    hour: hour,
                    dim: dim,
                    horizon: FocusPlan.horizon,
                    peak: FocusPlan.peak,
                    sun: _up,
                  ),
                  CustomPaint(painter: flight == null ? null : DialFlightPainter(flight, _flight)),
                  RepaintBoundary(
                    key: _field,
                    child: CustomPaint(
                      painter: FocusField(
                        plan,
                        tone,
                        time: Ambient.of(context),
                        sown: _sown,
                        growth: _growth,
                        minutes: _minutes,
                        color: color,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: pad.top + 8,
                    child: RoundButton(
                      _phase == _Phase.growing ? Icons.close_rounded : Icons.arrow_back_rounded,
                      label: _phase == _Phase.growing ? 'Stop early' : 'Back',
                      fill: tone.barInk.withValues(alpha: .14),
                      ink: tone.barInk,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  Positioned(
                    left: Gap.page,
                    right: Gap.page,
                    top: top,
                    child: IgnorePointer(
                      child: Swap(
                        duration: const Duration(milliseconds: 460),
                        child: KeyedSubtree(
                          key: ValueKey(_phase),
                          child: _headline(tone.ink, course),
                        ),
                      ),
                    ),
                  ),
                  if (_phase == _Phase.choosing) ...[
                    Positioned.fromRect(rect: plan.dial, child: _dial(plan, color)),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: plan.chips,
                      height: 46,
                      child: _choice(tone),
                    ),
                    Positioned(
                      left: plan.base.dx - SeedPress.middle.dx,
                      top: plan.base.dy - SeedPress.middle.dy,
                      child: SeedPress(tone: tone, color: color, onPlanted: _plant),
                    ),
                    Positioned(
                      left: Gap.page,
                      right: Gap.page,
                      bottom: pad.bottom + 16,
                      child: _hint(tone),
                    ),
                  ],
                  if (flight != null) _leaving(plan, flight, tone, color, pad),
                  if (_phase == _Phase.growing && _up)
                    Positioned(
                      key: const ValueKey('skip'),
                      left: Gap.page,
                      right: Gap.page,
                      bottom: pad.bottom + 8,
                      child: Appear(
                        from: Offset.zero,
                        child: AnimatedOpacity(
                          duration: context.motion(Moves.quick),
                          opacity: _skipping ? 0 : 1,
                          child: Center(
                            child: Press(
                              onTap: _skipping ? null : _skip,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  'Skip ahead, just to see it grow',
                                  style: T.label.tint(_onGrass(tone)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_phase == _Phase.grown)
                    Positioned(
                      key: const ValueKey('done'),
                      left: Gap.page,
                      right: Gap.page,
                      bottom: pad.bottom + 10,
                      child: Appear(
                        child: CampusButton(
                          'See the grove',
                          icon: Icons.forest_rounded,
                          onTap: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(builder: (_) => const GrovePage(latest: true)),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _headline(Color ink, Course course) => switch (_phase) {
    _Phase.choosing => SceneTitle(
      '$_minutes min of ${course.nick}',
      below: 'Longer makes a taller tree',
      ink: ink,
    ),
    _Phase.growing => AnimatedBuilder(
      animation: _growth,
      builder: (context, _) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(course.name, style: T.lead.size(17).tint(ink)),
            const SizedBox(height: 4),
            Text(
              _skipping ? _clock(Duration(minutes: _minutes) * (1 - _growth.value)) : _clock(_left),
              style: T.figureLarge.size(72).tint(ink),
            ),
            const SizedBox(height: 4),
            Text(
              'Put the phone down. The\u00A0tree\u00A0does\u00A0not\u00A0need\u00A0you.',
              style: T.body.size(16).weight(520).tint(ink),
            ),
          ],
        ),
      ),
    ),
    _Phase.grown => SceneTitle(
      'It is in the grove',
      above: course.name,
      below:
          '$_minutes minutes${switch (context.watch<GroveStore>().streak) {
            < 2 => '',
            final n => ', $n days in a row',
          }}',
      ink: ink,
    ),
  };

  Widget _dial(FocusPlan plan, Color color) => FocusDial(
    minutes: _minutes,
    onChanged: (m) => setState(() => _minutes = m),
    color: color,
    size: plan.dial.width,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: _minutes.toDouble()),
      duration: context.motion(const Duration(milliseconds: 500)),
      curve: Moves.spring,
      builder: (context, m, _) => CustomPaint(painter: _Preview(m, color, plan.dial.width)),
    ),
  );

  Widget _choice(SkyTone tone) => ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: Gap.page),
    children: [
      for (final c in _courses)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _CourseChip(c, on: c.code == _code, onTap: () => setState(() => _code = c.code)),
        ),
    ],
  );

  static Widget _hint(SkyTone tone) => IgnorePointer(
    child: Text(
      'Press the seed into the ground and hold',
      textAlign: TextAlign.center,
      style: T.lead.tint(_onGrass(tone)),
    ),
  );

  /// The dial, the courses and the hint while they disappear after planting. The
  /// face of the dial goes up in front of the hills and comes to rest behind them.
  Widget _leaving(FocusPlan plan, DialFlight flight, SkyTone tone, Color color, EdgeInsets pad) =>
      ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _sown,
            child: _dial(plan, color),
            builder: (context, dial) {
              final e = _flight.value;
              final (at, r) = flight.face(e);
              final marks = 1 - (e / .45).clamp(0.0, 1.0),
                  front = 1 - ((e - .4) / .4).clamp(0.0, 1.0);
              final down = 1 - (_sown.value / .24).clamp(0.0, 1.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (front > 0)
                    Opacity(
                      opacity: front,
                      child: CustomPaint(painter: DialFlightPainter(flight, _flight)),
                    ),
                  if (marks > 0)
                    Positioned.fromRect(
                      rect: plan.dial.shift(at - plan.dial.center),
                      child: Transform.scale(
                        scale: r / flight.face(0).$2,
                        child: Opacity(opacity: marks, child: dial),
                      ),
                    ),
                  if (down > 0) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: plan.chips + 12 * (1 - down),
                      height: 46,
                      child: Opacity(opacity: down, child: _choice(tone)),
                    ),
                    Positioned(
                      left: Gap.page,
                      right: Gap.page,
                      bottom: pad.bottom + 16,
                      child: Opacity(opacity: down, child: _hint(tone)),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      );

  static Color _onGrass(SkyTone tone) => Hues.on(tone.on(const Color(0xFF5E9C57)));
}

/// The tree inside the dial, as tall as the time chosen.
class _Preview extends CustomPainter {
  _Preview(this.minutes, this.color, this.dial);
  final double minutes;
  final Color color;
  final double dial;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset(dial / 2, dial * .79);
    final tone = SkyTone.at(11);
    canvas.drawOval(
      Rect.fromCenter(center: base, width: dial * .42, height: dial * .06),
      Paint()..color = tone.on(const Color(0xFF6BA95C)),
    );
    paintGroveTree(
      canvas,
      base,
      dial * (.2 + .4 * minutes / FocusDial.most),
      tone,
      growth: 1,
      flower: color,
      seed: 4,
    );
  }

  @override
  bool shouldRepaint(_Preview old) =>
      old.minutes != minutes || old.color != color || old.dial != dial;
}

class _CourseChip extends StatelessWidget {
  const _CourseChip(this.course, {required this.on, required this.onTap});
  final Course course;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Hues.toneSolid(course.tone);
    return Press(
      onTap: onTap,
      give: .92,
      selected: on,
      label: course.name,
      child: AnimatedContainer(
        duration: context.motion(Moves.quick),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: on ? color : const Color(0xFFFFF4E2).withValues(alpha: .92),
          shape: Corners.soft(15),
        ),
        child: Text(course.nick, style: T.label.tint(on ? Hues.on(color) : Hues.slipInk)),
      ),
    );
  }
}
