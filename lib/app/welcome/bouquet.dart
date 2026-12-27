import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../core/core.dart';
import '../../features/shared/me/roles/role_list.dart';

/// The animation that opens the app. It begins with the flower of the launch
/// screen, in the same place. The other twelve come out from behind it, and then
/// each flower goes to its row in the list of roles.
class Bouquet extends StatelessWidget {
  const Bouquet({super.key, required this.time, required this.rowOf});

  /// How far the animation is, from 0 to 1. It should take [length].
  final Animation<double> time;

  /// The middle of the badge of a role, on this page. Null while the list is
  /// not there yet.
  final Offset? Function(Role role) rowOf;

  static const length = Duration(milliseconds: 1250);

  /// The size of the flower on the launch screen of Android and the iPhone.
  static const flower = 192.0;

  /// When the first flower leaves, how long it is on its way, and how long the
  /// next one waits, in milliseconds.
  static const _go = 380.0, _way = 480.0, _step = 26.0;

  /// The part of [time] in which the rows of the list come in. Every row begins
  /// just before its flower lands.
  static final rows = Interval(
    (_go + _way - 160) / length.inMilliseconds,
    (_go + _way - 160 + _step / RoleList.step) / length.inMilliseconds,
  );

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: time.drive(
              Tween<double>(begin: 1, end: 0).chain(CurveTween(curve: const Interval(.3, .62))),
            ),
            child: ColoredBox(color: h.dark ? h.ground : RoleLook.of(Role.student).field),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: time,
            builder: (context, _) => _name(context, time.value * length.inMilliseconds),
          ),
        ),
        Positioned.fill(
          child: Flow.unwrapped(
            clipBehavior: Clip.none,
            delegate: _Flight(time, rowOf),
            children: [
              for (final role in RoleList.order)
                Blossom(
                  RoleLook.of(role).flower,
                  size: role == RoleList.order.first ? flower : _Flight.bud,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _name(BuildContext context, double ms) {
    final came = _span(ms, 40, 340, Moves.calm), left = _span(ms, _go - 40, _go + 200);
    if (left == 1) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.center,
      child: Transform.translate(
        offset: Offset(0, flower * .5 + _Flight.bud + 46 - 26 * left),
        child: Opacity(
          opacity: math.min(1, came * 2) * (1 - left),
          child: Text(
            University.short,
            textScaler: TextScaler.noScaling,
            style: T
                .style(46, 300 + 480 * came, width: 75 + 40 * came, height: 1, track: -1.2)
                .tint(context.hues.ink),
          ),
        ),
      ),
    );
  }
}

/// How far [ms] is on the way from [from] to [to], between 0 and 1.
double _span(double ms, double from, double to, [Curve curve = Curves.linear]) =>
    curve.transform(((ms - from) / (to - from)).clamp(0.0, 1.0));

class _Flight extends FlowDelegate {
  _Flight(this.time, this.rowOf) : super(repaint: time);
  final Animation<double> time;
  final Offset? Function(Role role) rowOf;

  /// The size of the twelve smaller flowers in the bouquet.
  static const bud = 74.0;
  static const _ring = 108.0;

  static double _size(int i) => i == 0 ? Bouquet.flower : bud;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(Size.square(_size(i)));

  @override
  void paintChildren(FlowPaintingContext context) {
    // The first flower of the list is painted last, so it lies in front.
    for (var i = RoleList.order.length - 1; i >= 0; i--) {
      _paint(context, i, time.value * Bouquet.length.inMilliseconds);
    }
  }

  void _paint(FlowPaintingContext context, int i, double ms) {
    final came = i == 0
        ? 1.0
        : _span(ms, 30 + _place(i).abs() * 60, 270 + _place(i).abs() * 60, Moves.spring);
    if (came <= 0) return;
    final lands = Bouquet._go + math.min(i, 9) * Bouquet._step + Bouquet._way,
        way = _span(ms, lands - Bouquet._way, lands, Curves.easeInOutCubic);
    // On landing it fades into the badge that lies below it.
    final fade = 1 - _span(ms, lands - 60, lands + 120);
    if (fade <= 0) return;
    // The ring goes on turning while they leave it.
    final angle = _place(i) + way * .9;
    var at = context.size.center(
      i == 0
          ? Offset.zero
          : Offset(math.sin(angle), -math.cos(angle)) * _ring * lerpDouble(.35, 1, came)!,
    );
    if (way > 0) at = Offset.lerp(at, rowOf(RoleList.order[i]) ?? at, way)!;
    final size = lerpDouble(_size(i) * lerpDouble(.2, 1, came)!, RoleList.badge, way)!;
    // The large one takes a breath before it goes.
    final breath = i == 0 ? 1 + .06 * math.sin(math.pi * _span(ms, 60, Bouquet._go + 60)) : 1.0;
    final scale = size * breath / _size(i);
    context.paintChild(
      i,
      opacity: fade,
      transform: Matrix4.translationValues(at.dx, at.dy, 0)
        ..rotateZ((i == 0 ? 0 : (came - 1) * 1.4) + way * 2 * math.pi)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-_size(i) / 2, -_size(i) / 2, 0, 1),
    );
  }

  /// Where on the ring flower [i] stands, clockwise from the top. The upper
  /// ones go to the upper rows, so nobody gets in the way of another.
  static double _place(int i) => (i ~/ 2) * (i.isEven ? -1 : 1) * math.pi / 6;

  @override
  bool shouldRepaint(_Flight old) => false;
}
