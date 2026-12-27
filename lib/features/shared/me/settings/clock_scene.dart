import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'planet_scene.dart';

/// The planet as a control. Take the sun or the moon and carry it to another
/// hour; when you let go, the whole campus goes there.
class ClockScene extends StatefulWidget {
  const ClockScene({super.key, required this.height, required this.carried});
  final double height;

  /// Set by the scene: the hour it shows while the sun is on its way to another
  /// one, and null once the campus has that hour.
  final ValueNotifier<double?> carried;

  @override
  State<ClockScene> createState() => ClockSceneState();
}

/// Public, so that the buttons on the settings page can call [goTo].
class ClockSceneState extends State<ClockScene> with SingleTickerProviderStateMixin {
  /// The hour shown while the sun moves. It counts on past midnight, so 25 is one
  /// in the morning.
  late final _turning = AnimationController.unbounded(vsync: this);
  bool _moving = false;
  bool _held = false;

  /// Whether the finger took the moon and not the sun.
  bool _byMoon = false;
  bool _learned = false;
  int _notch = 0;
  double _finger = 0;

  @override
  void initState() {
    super.initState();
    _turning.addListener(() => widget.carried.value = _moving ? _turning.value % 24 : null);
  }

  @override
  void dispose() {
    _turning.dispose();
    super.dispose();
  }

  CampusClock get _clock => context.campus.clock;
  double get _phoneHour {
    final d = _clock.now.subtract(_clock.shift);
    return d.hour + d.minute / 60;
  }

  double _angle(Offset at, PlanetPlan plan) {
    final d = at - plan.centre;
    return math.atan2(d.dx, -d.dy);
  }

  void _grab(DragStartDetails d, PlanetPlan plan) {
    _turning.stop();
    if (!_moving) _turning.value = _clock.hour;
    _finger = _angle(d.localPosition, plan);
    _byMoon = math.cos(_finger - PlanetPlan.angleAt(_turning.value)) < 0;
    _notch = _turning.value.floor();
    Buzz.tap(context);
    setState(() => _moving = _held = _learned = true);
  }

  void _drag(DragUpdateDetails d, PlanetPlan plan) {
    final a = _angle(d.localPosition, plan);
    var turn = a - _finger;
    if (turn > math.pi) turn -= 2 * math.pi;
    if (turn < -math.pi) turn += 2 * math.pi;
    _finger = a;
    _turning.value += turn / (2 * math.pi) * 24;
    _tick();
  }

  void _tick() {
    final n = _turning.value.floor();
    if (n != _notch) Buzz.tick(context);
    _notch = n;
  }

  Future<void> _release(DragEndDetails d, PlanetPlan plan) async {
    setState(() => _held = false);
    // The part of the throw that runs along the path keeps the sun going.
    final a = _finger;
    final v = d.velocity.pixelsPerSecond;
    final along = (v.dx * math.cos(a) + v.dy * math.sin(a)) / plan.orbit / (2 * math.pi) * 24;
    if (!context.calm && along.abs() > 1.5) {
      _turning.addListener(_tick);
      await _turning
          .animateWith(
            FrictionSimulation(
              .02,
              _turning.value,
              along.clamp(-30, 30),
              tolerance: const Tolerance(velocity: .4),
            ),
          )
          .orCancel
          .catchError((_) {});
      _turning.removeListener(_tick);
    }
    if (!mounted || _held) return;
    _clock.jumpTo(_turning.value % 24);
    _arrive();
  }

  void _arrive() {
    setState(() => _held = _moving = false);
    widget.carried.value = null;
  }

  /// Carries the sun to [hour] the short way round, or back to the time on the
  /// phone when it is null. The clock of the campus changes once the sun is there.
  Future<void> goTo(double? hour) async {
    final from = _moving ? _turning.value : _clock.hour;
    var by = ((hour ?? _phoneHour) - from) % 24;
    if (by > 12) by -= 24;
    Buzz.tap(context);
    if (!context.calm && by.abs() > .02) {
      _turning.value = from;
      setState(() => _moving = true);
      final long = Duration(milliseconds: 700 + (by.abs() * 60).round());
      await _turning
          .animateTo(from + by, duration: long, curve: Curves.easeInOutCubic)
          .orCancel
          .catchError((_) {});
      if (!mounted || _held) return;
    }
    hour == null ? _clock.followDevice() : _clock.jumpTo(hour);
    _arrive();
  }

  @override
  Widget build(BuildContext context) {
    final clock = context.watch<CampusClock>();
    final dim = context.hues.dark ? .22 : 0.0;
    return LayoutBuilder(
      builder: (context, box) {
        // The path starts right under the two lines of the headline.
        final head = MediaQuery.paddingOf(context).top + 58;
        final top =
            head + 66 * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15).scale(16) / 16;
        final plan = PlanetPlan(Size(box.maxWidth, widget.height), top);
        return AnimatedBuilder(
          animation: _turning,
          builder: (context, _) {
            final hour = _moving ? _turning.value % 24 : clock.hour;
            final ink = SkyTone.at(hour, dim: dim).inkOver(.25, .55);
            return Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  slider: true,
                  label: 'Campus clock',
                  value: Fmt.time(DateTime(2000).add(Duration(minutes: (hour * 60).round()))),
                  increasedValue: 'One hour later',
                  decreasedValue: 'One hour earlier',
                  onIncrease: () => goTo((_clock.hour + 1) % 24),
                  onDecrease: () => goTo((_clock.hour - 1) % 24),
                  child: RawGestureDetector(
                    behavior: HitTestBehavior.deferToChild,
                    // Wins over the scrolling of the page, so that a drag on the
                    // path always moves the sun.
                    gestures: {
                      EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(
                        EagerPan.new,
                        (r) => r
                          ..dragStartBehavior = DragStartBehavior.down
                          ..onStart = ((d) => _grab(d, plan))
                          ..onUpdate = ((d) => _drag(d, plan))
                          ..onEnd = ((d) => _release(d, plan))
                          ..onCancel = _arrive,
                      ),
                    },
                    child: CustomPaint(
                      painter: _RingTarget(plan),
                      child: IgnorePointer(
                        child: PlanetScene(
                          hour: hour,
                          phoneHour: _phoneHour,
                          held: _held ? (_byMoon ? 12 : 0) : null,
                          hint: !_learned && !_moving,
                          top: top,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: Gap.page,
                  right: Gap.page,
                  top: head,
                  child: IgnorePointer(
                    child: SceneTitle(_part(hour), below: _below(hour), ink: ink),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static String _part(double hour) => switch (hour) {
    < 4.8 => 'Deep night',
    < 7 => 'Sunrise',
    < 11.5 => 'Morning',
    < 14 => 'Midday',
    < 17 => 'Afternoon',
    < 19 => 'Sunset',
    < 21 => 'Evening',
    _ => 'Night',
  };

  String _below(double hour) {
    if (_held) return 'Let go, the campus follows';
    if (!_moving && _clock.followsDevice) {
      return _learned
          ? 'Same as your phone'
          : 'Drag the ${hour > sunrise - .5 && hour < sunset + .5 ? 'sun' : 'moon'} to another hour';
    }
    var gap = (hour - _phoneHour) % 24;
    if (gap > 12) gap -= 24;
    final far = Duration(minutes: (gap.abs() * 60).round());
    if (far.inMinutes < 1) return 'Same as your phone';
    return '${Fmt.span(far)} ${gap > 0 ? 'ahead of' : 'behind'} your phone';
  }
}

/// Paints nothing. It limits touches to the path of the sun, so that a finger
/// anywhere else scrolls the page.
class _RingTarget extends CustomPainter {
  _RingTarget(this.plan);
  final PlanetPlan plan;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool hitTest(Offset position) => ((position - plan.centre).distance - plan.orbit).abs() < 34;

  @override
  bool shouldRepaint(_RingTarget old) =>
      old.plan.orbit != plan.orbit || old.plan.centre != plan.centre;
}
