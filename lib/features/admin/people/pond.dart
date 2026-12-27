import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../../shared/places/notices/bouquet.dart';

/// Everyone at the university as flowers on a pond, one for each role. The more
/// people have a role, the larger its flower. Tap one to see who they are. A
/// finger drawn through the water pushes the flowers about.
class Pond extends StatefulWidget {
  const Pond({
    super.key,
    required this.counts,
    required this.chosen,
    required this.onRole,
    required this.hour,
  });
  final Map<Role, int> counts;
  final Role? chosen;
  final ValueChanged<Role> onRole;
  final double hour;

  @override
  State<Pond> createState() => _PondState();
}

class _PondState extends State<Pond> with SingleTickerProviderStateMixin {
  /// Where each flower floats, as a share of the width and height.
  static const _homes = {
    Role.student: Offset(.29, .37),
    Role.teacher: Offset(.667, .13),
    Role.guardian: Offset(.875, .1),
    Role.security: Offset(.88, .29),
    Role.transport: Offset(.66, .355),
    Role.warden: Offset(.87, .49),
    Role.cafeteria: Offset(.645, .565),
    Role.health: Offset(.445, .7),
    Role.facilities: Offset(.87, .67),
    Role.admissions: Offset(.62, .765),
    Role.accounts: Offset(.15, .78),
    Role.librarian: Offset(.84, .865),
    Role.admin: Offset(.4, .855),
  };

  late final Ticker _ticker = createTicker(_float);
  final _moved = ValueNotifier(0);
  final _off = {for (final r in Role.values) r: Offset.zero};
  final _speed = {for (final r in Role.values) r: Offset.zero};
  Offset? _finger;
  Duration _last = Duration.zero;
  Size _size = Size.zero;

  @override
  void dispose() {
    _ticker.dispose();
    _moved.dispose();
    super.dispose();
  }

  double _radius(Role r) {
    final most = math.min(_size.width * .255, 104.0);
    return most *
        math.sqrt((widget.counts[r] ?? 0) / math.max(1, widget.counts[Role.student] ?? 1));
  }

  Offset _home(Role r) => Offset(_homes[r]!.dx * _size.width, _homes[r]!.dy * _size.height);

  void _stir(PointerEvent e) {
    if (context.calm) return;
    _finger = e.localPosition;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _float(Duration at) {
    final dt = math.min(.032, (at - _last).inMicroseconds / 1e6);
    _last = at;
    var still = _finger == null;
    for (final r in Role.values) {
      var push = _off[r]! * -26.0 - _speed[r]! * 3.4;
      if (_finger case final f?) {
        final away = _home(r) + _off[r]! - f, near = _radius(r) + 46;
        // The flower of the students is so large that it hardly moves.
        if (away.distance < near && away.distance > .1) {
          push += away / away.distance * (near - away.distance) * (r == Role.student ? 5 : 46);
        }
      }
      _speed[r] = _speed[r]! + push * dt;
      _off[r] = _off[r]! + _speed[r]! * dt;
      if (_off[r]!.distance > .3 || _speed[r]!.distance > 1) still = false;
    }
    if (still) _ticker.stop();
    _moved.value++;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 456,
    child: LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        final water = _Water(widget.hour, dark: context.hues.dark);
        return Listener(
          onPointerDown: _stir,
          onPointerMove: _stir,
          onPointerUp: (_) => _finger = null,
          onPointerCancel: (_) => _finger = null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: LivePaint(water.paint, of: water)),
              for (final MapEntry(key: role, value: count) in widget.counts.entries)
                if (count > 0)
                  Positioned(
                    left: _home(role).dx - _reach(role),
                    top: _home(role).dy - _radius(role) - 12,
                    width: _reach(role) * 2,
                    child: Sway(
                      also: _moved,
                      slide: (_) => _off[role]!,
                      child: _Floating(
                        role,
                        count,
                        radius: _radius(role),
                        water: water,
                        chosen: widget.chosen == null ? null : widget.chosen == role,
                        onTap: () => widget.onRole(role),
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    ),
  );

  /// Half the width of what can be tapped: the flower, or its name.
  double _reach(Role r) => math.max(44, _radius(r) + 10);
}

/// One flower on its leaf, with its name and number.
class _Floating extends StatelessWidget {
  const _Floating(
    this.role,
    this.count, {
    required this.radius,
    required this.water,
    required this.chosen,
    required this.onTap,
  });
  final Role role;
  final int count;
  final double radius;
  final _Water water;

  /// Whether this flower is the chosen one. Null while none is.
  final bool? chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final turn = stableHash(role.name) % 628 / 100;
    return Press(
      selected: chosen ?? false,
      label: '${groupOf(role)}, $count',
      onTap: () {
        Buzz.tick(context);
        onTap();
      },
      give: .94,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: radius * 2 + 24,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: chosen == false ? .3 : 1),
              duration: context.motion(Moves.settle),
              curve: Moves.ease,
              builder: (context, open, _) => CustomPaint(
                painter: _LeafPainter(water, radius + 9, turn, bright: chosen ?? false),
                child: Center(
                  child: Sway(
                    turn: (time) => math.sin(time * .5 + turn) * .1 * math.pi,
                    child: CustomPaint(
                      size: Size.square(radius * 2),
                      painter: BlossomPainter(
                        spec: RoleLook.of(role).flower,
                        open: open,
                        spin: turn,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle.merge(
                // A shadow, so that the letters stay readable over the fish.
                style: TextStyle(shadows: [Shadow(color: water._deep, blurRadius: 5)]),
                child: ExcludeSemantics(
                  child: Text.rich(
                    TextSpan(
                      text: '${groupOf(role)} ',
                      children: [TextSpan(text: '$count', style: T.label.tint(_Water.foam))],
                    ),
                    maxLines: 1,
                    style: T.small.weight(560).tint(_Water.foam),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter(this.water, this.radius, this.turn, {required this.bright});
  final _Water water;
  final double radius;
  final double turn;
  final bool bright;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    water.leaf(canvas, radius, turn, bright: bright);
  }

  @override
  bool shouldRepaint(_LeafPainter old) =>
      old.water != water || old.radius != radius || old.turn != turn || old.bright != bright;
}

/// The pond by the hour: teal by day, copper light at dusk, deep at night.
@immutable
class _Water {
  const _Water(this.hour, {required this.dark});
  final double hour;
  final bool dark;

  static const foam = Color(0xFFF6FFF6);

  SkyTone get _sky => SkyTone.at(hour, dim: dark ? .3 : 0);
  double get _night => math.max(_sky.night, dark ? .6 : 0);
  Color _lit(Color day, Color night) => Color.lerp(day, night, _night)!;

  Color get _deep => _lit(const Color(0xFF12616B), const Color(0xFF0E2B40));
  Color get _shallow => _lit(const Color(0xFF1B727A), const Color(0xFF143850));

  void leaf(Canvas canvas, double r, double turn, {required bool bright}) {
    final p = Paint(), notch = turn + 1;
    Path pad(double r) => Path()
      ..moveTo(math.cos(notch) * r * .25, math.sin(notch) * r * .25)
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: r), notch + .2, math.pi * 2 - .4, false)
      ..close();
    canvas.drawPath(pad(r).shift(const Offset(0, 4)), p..color = const Color(0x3806202B));
    if (bright) canvas.drawPath(pad(r + 4), p..color = foam);
    canvas.drawPath(pad(r), p..color = _lit(const Color(0xFF3F9A5B), const Color(0xFF23614C)));
    final vein = Paint()
      ..color = _lit(const Color(0xFF63B573), const Color(0xFF35795B))
      ..strokeWidth = 1.4;
    for (var i = 1; i < 9; i++) {
      final a = notch + i * math.pi * 2 / 9;
      canvas.drawLine(Offset.zero, Offset(math.cos(a), math.sin(a)) * r * .9, vein);
    }
  }

  void paint(Canvas canvas, Size size, double time) {
    final w = size.width, h = size.height, p = Paint();
    // The bank dips in and out at both ends of the pond. It goes on past the
    // sides, because few screens are a whole number of steps wide.
    Path shore(double inset) {
      final path = Path()..moveTo(0, 9 + inset);
      for (var x = 0.0; x < w + 6; x += 6) {
        path.lineTo(x, 9 + inset + math.sin(x / 47) * 6 + math.sin(x / 19 + 1) * 2);
      }
      for (var x = w + 6; x > -6; x -= 6) {
        path.lineTo(x, h - 9 - inset + math.sin(x / 53 + 2) * 6 + math.sin(x / 21) * 2);
      }
      return path..close();
    }

    canvas
      ..drawPath(shore(0), p..color = _lit(const Color(0xFF8CCB9B), const Color(0xFF1D4A45)))
      ..save()
      ..clipPath(shore(7))
      ..drawRect(Offset.zero & size, p..color = _shallow)
      ..drawOval(
        Rect.fromCenter(center: Offset(w * .3, h * .38), width: w * 1.1, height: h * .8),
        p..color = _deep,
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(w * .86, h * .74), width: w * .9, height: h * .6),
        p..color = _deep,
      );
    final glint = Color.lerp(_shallow, _sky.low, .34)!;
    final d = Dice(31);
    for (var i = 0; i < 26; i++) {
      final long = 16 + d.unit() * 34,
          y = h * d.unit(),
          x = (w + 120) * d.unit() - 60 + math.sin(time * .35 + i) * 9;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, long, 2), const Radius.circular(1)),
        p..color = glint.withValues(alpha: .28 + .3 * math.sin(time * .8 + i * 1.7).abs()),
      );
    }
    for (final (i, c) in const [Color(0xFFFF8A4C), Color(0xFFFFE3C2), Color(0xFFF2B33C)].indexed) {
      _koi(
        canvas,
        size,
        time * .1 + i * 2.1,
        i,
        _lit(c, Color.lerp(c, const Color(0xFF14304A), .55)!),
        time,
      );
    }
    canvas.restore();
  }

  /// A fish on its slow round below the leaves.
  void _koi(Canvas canvas, Size size, double t, int i, Color color, double time) {
    Offset at(double t) => Offset(
      size.width * (.5 + .44 * math.sin(t * (1 + i * .13))),
      size.height * (.6 + .33 * math.cos(t * (.8 + i * .21) + i)),
    );
    final here = at(t), way = at(t + .02) - here, wag = math.sin(time * 4 + i) * .22;
    canvas
      ..save()
      ..translate(here.dx, here.dy)
      ..rotate(way.direction);
    final p = Paint()..color = color.withValues(alpha: .4);
    canvas
      ..drawPath(
        Path()
          ..moveTo(15, 0)
          ..cubicTo(11, -7, -4, -6, -15, wag * 14)
          ..cubicTo(-4, 6, 11, 7, 15, 0),
        p,
      )
      ..drawPath(
        Path()
          ..moveTo(-12, wag * 11)
          ..lineTo(-24, wag * 30 - 6)
          ..lineTo(-20, wag * 24)
          ..lineTo(-24, wag * 30 + 6)
          ..close(),
        p,
      )
      ..drawOval(const Rect.fromLTRB(1, -9, 6, 9), p)
      ..restore();
  }

  @override
  bool operator ==(Object other) => other is _Water && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
