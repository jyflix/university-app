import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../course_look.dart';
import 'focus_dial.dart';
import 'grove_field.dart';
import 'grove_page.dart';
import 'seed.dart';
import 'tree.dart';

enum _Phase { choosing, growing, grown }

/// Work without the phone. Choose a course and a time, press a seed into the
/// ground, and a tree grows for exactly that long. The campus clock measures
/// it, so it is right after the app was away.
class FocusPage extends StatefulWidget {
  const FocusPage({super.key});

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with TickerProviderStateMixin {
  _Phase _phase = _Phase.choosing;
  int _minutes = 25;
  late String _code = context.campus.timetable.nowOrNext(context.me.section!, context.campus.clock.now)?.course.code ?? TimetableStore.attended.first;

  /// This term's courses, the one of the current class first.
  late final _courses = [context.campus.timetable.course(_code), for (final c in TimetableStore.courses.take(7)) if (c.code != _code) c];
  DateTime? _since;
  Timer? _tick;

  /// Growth on screen. Follows the clock, or runs ahead of it in the demo.
  late final _growth = AnimationController(vsync: this);
  bool _skipping = false;
  final _tree = GlobalKey();

  static const _horizon = .7;

  @override
  void dispose() {
    _tick?.cancel();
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
    _since = context.campus.clock.now;
    setState(() => _phase = _Phase.growing);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _follow());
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
    if (!context.calm) await _growth.animateTo(1, duration: const Duration(milliseconds: 4200), curve: Curves.easeInOutSine).orCancel.catchError((_) {});
    if (mounted) _finish();
  }

  void _finish() {
    if (_phase != _Phase.growing) return;
    _tick?.cancel();
    _growth.value = 1;
    context.campus.grove.plant(_minutes, _code);
    Buzz.thud(context);
    setState(() => _phase = _Phase.grown);
    PetalBurst.fire(_tree.currentContext ?? context, Flowers.gulmohar, count: 32);
  }

  Future<void> _leave() async {
    final go = await confirm(context, title: 'Leave the tree alone?', line: 'It has ${_clock(_left)} to go. If you leave now, nothing is planted.', yes: 'Leave', no: 'Keep growing');
    if (go && mounted) Navigator.of(context).pop();
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(hour, dim: dim);
    final pad = MediaQuery.paddingOf(context);
    final course = context.campus.timetable.course(_code);
    final color = Hues.toneSolid(course.tone);
    return PopScope(
      canPop: _phase != _Phase.growing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(onDark: tone.darkSky),
        child: Material(
          child: LayoutBuilder(builder: (context, box) {
            final size = box.biggest;
            final ground = size.height * _horizon;
            final base = Offset(size.width / 2, ground + size.height * .06);
            final tall = math.min(size.height * .4, treeHeight(_minutes) * 2.1);
            return Stack(fit: StackFit.expand, children: [
              Sky(hour: hour, dim: dim, horizon: _horizon, peak: .5),
              RepaintBoundary(
                key: _tree,
                child: CustomPaint(
                  painter: _FocusField(tone, Ambient.of(context), _growth, ground: ground, base: base, tall: tall, color: color, show: _phase != _Phase.choosing),
                ),
              ),
              Positioned(
                left: 14,
                top: pad.top + 8,
                child: RoundButton(_phase == _Phase.growing ? Icons.close_rounded : Icons.arrow_back_rounded, label: _phase == _Phase.growing ? 'Leave early' : 'Back', fill: tone.ink.withValues(alpha: .14), ink: tone.ink, onTap: () => Navigator.of(context).maybePop()),
              ),
              Positioned(
                left: Gap.page,
                right: Gap.page,
                top: pad.top + 62,
                child: IgnorePointer(child: _headline(tone, course, now)),
              ),
              ...switch (_phase) {
                _Phase.choosing => _choosing(size, tone, color, base, pad),
                _Phase.growing => _growing(tone, pad),
                _Phase.grown => _grown(pad),
              },
            ]);
          }),
        ),
      ),
    );
  }

  Widget _headline(SkyTone tone, Course course, DateTime now) => switch (_phase) {
        _Phase.choosing => SceneTitle('$_minutes min of ${course.nick}', below: 'Longer makes a taller tree', ink: tone.ink),
        _Phase.growing => AnimatedBuilder(
            animation: _growth,
            builder: (context, _) => MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(course.name, style: T.lead.size(17).tint(tone.ink)),
                const SizedBox(height: 4),
                Text(_skipping ? _clock(Duration(minutes: _minutes) * (1 - _growth.value)) : _clock(_left), style: T.figureLarge.size(72).tint(tone.ink)),
                const SizedBox(height: 4),
                Text('Put the phone down. The tree does not need you.', style: T.body.size(16).weight(520).tint(tone.ink)),
              ]),
            ),
          ),
        _Phase.grown => SceneTitle('It is in the grove', above: course.name, below: '$_minutes minutes. ${Fmt.plural(context.watch<GroveStore>().streak, 'day')} in a row.', ink: tone.ink),
      };

  List<Widget> _choosing(Size size, SkyTone tone, Color color, Offset base, EdgeInsets pad) {
    final top = pad.top + 62 + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15).scale(74);
    final chips = size.height * _horizon - 56;
    final dial = math.min(size.width * .68, chips - top - 18);
    return [
      Positioned(
        left: (size.width - dial) / 2,
        top: top + (chips - top - dial) / 2,
        child: FocusDial(
          minutes: _minutes,
          onChanged: (m) => setState(() => _minutes = m),
          color: color,
          size: dial,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _minutes.toDouble()),
            duration: context.motion(const Duration(milliseconds: 500)),
            curve: Moves.spring,
            builder: (context, m, _) => CustomPaint(painter: _Preview(m, color, dial)),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: chips,
        height: 46,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: Gap.page), children: [
          for (final c in _courses)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _CourseChip(c, on: c.code == _code, tone: tone, onTap: () => setState(() => _code = c.code)),
            ),
        ]),
      ),
      Positioned(
        left: base.dx - 75,
        top: base.dy - 52,
        child: SeedPress(tone: tone, color: color, onPlanted: _plant),
      ),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        bottom: pad.bottom + 16,
        child: IgnorePointer(child: Text('Press the seed into the ground and hold', textAlign: TextAlign.center, style: T.lead.tint(_onGrass(tone)))),
      ),
    ];
  }

  static Color _onGrass(SkyTone tone) => Hues.on(tone.on(const Color(0xFF5E9C57)));

  List<Widget> _growing(SkyTone tone, EdgeInsets pad) => [
        Positioned(
          left: Gap.page,
          right: Gap.page,
          bottom: pad.bottom + 8,
          child: AnimatedOpacity(
            duration: context.motion(Moves.quick),
            opacity: _skipping ? 0 : 1,
            child: Center(
              child: Press(
                onTap: _skipping ? null : _skip,
                child: Padding(padding: const EdgeInsets.all(14), child: Text('Skip ahead (demo)', style: T.label.tint(_onGrass(tone)))),
              ),
            ),
          ),
        ),
      ];

  List<Widget> _grown(EdgeInsets pad) => [
        Positioned(
          left: Gap.page,
          right: Gap.page,
          bottom: pad.bottom + 10,
          child: Appear(
            child: Column(children: [
              CampusButton('See the grove', icon: Icons.forest_rounded, onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const GrovePage()))),
            ]),
          ),
        ),
      ];
}

/// Hills, grass, and the one tree that matters.
class _FocusField extends CustomPainter {
  _FocusField(this.tone, this.time, this.growth, {required this.ground, required this.base, required this.tall, required this.color, required this.show}) : super(repaint: Listenable.merge([time, growth]));
  final SkyTone tone;
  final ValueNotifier<double> time;
  final Animation<double> growth;
  final double ground;
  final Offset base;
  final double tall;
  final Color color;
  final bool show;

  @override
  void paint(Canvas canvas, Size size) {
    paintHills(canvas, size, tone, y: ground - 6, seed: 5);
    paintTree(canvas, Offset(size.width * .08, ground + 4), 78, tone, far: .3, seed: 3);
    paintTree(canvas, Offset(size.width * .94, ground + 2), 62, tone, far: .3, seed: 8);
    paintMeadow(canvas, size, tone, ground);
    if (!show) return;
    canvas
      ..drawOval(Rect.fromCenter(center: base + const Offset(0, 4), width: 96, height: 24), Paint()..color = tone.on(const Color(0xFF4A3230)))
      ..drawOval(Rect.fromCenter(center: base + const Offset(0, 1), width: 90, height: 20), Paint()..color = tone.on(const Color(0xFF7A5442)));
    // Something shows above the ground from the first second.
    paintGroveTree(canvas, base, tall, tone, growth: .05 + .95 * growth.value, flower: color, time: time.value, seed: 4);
  }

  @override
  bool shouldRepaint(_FocusField old) => old.tone != tone || old.ground != ground || old.tall != tall || old.color != color || old.show != show;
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
    canvas.drawOval(Rect.fromCenter(center: base, width: dial * .42, height: dial * .06), Paint()..color = tone.on(const Color(0xFF6BA95C)));
    paintGroveTree(canvas, base, dial * (.2 + .4 * minutes / FocusDial.most), tone, growth: 1, flower: color, seed: 4);
  }

  @override
  bool shouldRepaint(_Preview old) => old.minutes != minutes || old.color != color || old.dial != dial;
}

class _CourseChip extends StatelessWidget {
  const _CourseChip(this.course, {required this.on, required this.tone, required this.onTap});
  final Course course;
  final bool on;
  final SkyTone tone;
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
        decoration: ShapeDecoration(color: on ? color : const Color(0xFFFFF4E2).withValues(alpha: .92), shape: Corners.soft(15)),
        child: Text(course.nick, style: T.label.tint(on ? Hues.on(color) : Hues.slipInk)),
      ),
    );
  }
}
