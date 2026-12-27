import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'hold_disc.dart' show alarmRed;

/// A call for help in three shots: whoever called, where they are; whoever set
/// out, with the campus passing by; and the two of them together. After dark
/// the helper carries a torch.
class AlertScene extends StatefulWidget {
  const AlertScene({
    super.key,
    required this.alert,
    required this.status,
    required this.hour,
    required this.tone,
    required this.clear,
  });
  final SosAlert alert;
  final AlertStatus status;
  final double hour;
  final SkyTone tone;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  @override
  State<AlertScene> createState() => _AlertSceneState();
}

class _AlertSceneState extends State<AlertScene> with TickerProviderStateMixin {
  /// Where the picture is: with whoever called (0) or with whoever set out (1).
  late final _pan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: _coming ? 1 : 0,
  );

  /// The last stretch, which the helper runs once the call is closed, until the
  /// two stand side by side (1).
  late final _meet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    value: _over ? 1 : 0,
  );

  bool get _coming => widget.status == AlertStatus.responding;
  bool get _over => widget.status == AlertStatus.resolved;

  /// When the helper set out and when the last stretch began, in seconds of
  /// [Ambient].
  double? _since, _until;

  double get _time => Ambient.of(context).value;

  /// Seconds on the way.
  double _walked() => _since == null ? 0 : (_until ?? _time) - _since!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // When the page opens while the helper is already walking, they are shown
    // some way along.
    if (_coming) {
      _since ??=
          _time -
          math.max(2.3, context.campus.clock.now.difference(widget.alert.at).inSeconds % 600);
    }
  }

  @override
  void didUpdateWidget(AlertScene old) {
    super.didUpdateWidget(old);
    if (old.status == widget.status) return;
    if (_coming) {
      _since = context.calm ? _time - 2.3 : _time;
      context.calm ? _pan.value = 1 : _pan.forward(from: 0);
    }
    if (_over) {
      _until = _time;
      context.calm ? _meet.value = 1 : _meet.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pan.dispose();
    _meet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(widget.alert.personId);
    final place = University.places.where((p) => p.name == widget.alert.place).firstOrNull;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final plan = _Plan(box.biggest, widget.clear);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _ShotPainter(
                      plan: plan,
                      tone: widget.tone,
                      hour: widget.hour,
                      kind: place?.kind ?? PlaceKind.academic,
                      who: who.face,
                      helper: people.find(widget.alert.responderId)?.face,
                      over: _over,
                      pan: _pan,
                      meet: _meet,
                      time: Ambient.of(context),
                      walked: _walked,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: plan.ground - plan.tall * 1.42 - 30,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pan, _meet]),
                  builder: (context, child) {
                    final come = Curves.easeOutBack.transform(
                      ((_pan.value - .66) / .34).clamp(0, 1),
                    );
                    return Transform.scale(
                      scale: come * (1 - (_meet.value * 5).clamp(0, 1)),
                      child: child,
                    );
                  },
                  child: CustomPaint(
                    painter: _BubblePainter(Ambient.of(context)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
                      child: FaceAvatar.of(who, size: 46),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

@immutable
class _Plan {
  const _Plan(this.size, this.clear);
  final Size size;
  final double clear;

  double get ground => size.height - 46;

  /// Height of a person. Everything else is measured in people.
  double get tall => math.min(118, (ground - clear) * .52);

  /// From the left: where whoever called stands, where the helper walks, and
  /// where the helper stops beside them.
  double get caller => size.width * .65;
  double get walker => size.width * .34;
  double get beside => caller - tall * .6;

  /// How far off the place lies while the picture is with the helper: more than
  /// the screen, so that nothing of it can be seen.
  double get far => size.width + tall * 1.9;

  /// The distance between two trees or lamps on the way.
  double get apart => tall * 1.5;

  @override
  bool operator ==(Object other) => other is _Plan && other.size == size && other.clear == clear;
  @override
  int get hashCode => Object.hash(size, clear);
}

class _ShotPainter extends CustomPainter {
  _ShotPainter({
    required this.plan,
    required this.tone,
    required this.hour,
    required this.kind,
    required this.who,
    required this.helper,
    required this.over,
    required this.pan,
    required this.meet,
    required this.time,
    required this.walked,
  }) : super(repaint: Listenable.merge([time, pan, meet]));
  final _Plan plan;
  final SkyTone tone;
  final double hour;
  final PlaceKind kind;
  final Face who;
  final Face? helper;
  final bool over;
  final Animation<double> pan;
  final Animation<double> meet;
  final ValueNotifier<double> time;

  /// Seconds on the way.
  final double Function() walked;

  static const _walls = [
    Color(0xFFE79A86),
    Color(0xFFF1B98C),
    Color(0xFFB9A7E0),
    Color(0xFF8CC3B4),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, ground = plan.ground, tall = plan.tall, far = plan.far;
    final p = Curves.easeInOutCubic.transform(pan.value),
        m = Curves.easeInOutSine.transform(meet.value);

    // The helper walks until the call is closed and runs the rest. The steps
    // come out whole, so that they stop on both feet.
    final stride = tall * .3;
    final began = walked() * tall / stride + 1;
    final steps = began + ((began + 8).ceilToDouble() - began) * m;
    final gone = began * stride + far * m;
    final off = far * p * (1 - m);

    paintHills(canvas, size, tone, y: ground - 44, seed: 4, layers: 2);
    _skyline(canvas, w, (gone - far * p) * .4);
    canvas
      ..drawRect(
        Rect.fromLTRB(0, ground - 8, w, size.height),
        Paint()..color = tone.on(const Color(0xFF5E9C57)),
      )
      ..drawRect(
        Rect.fromLTRB(0, ground - 4, w, ground + 12),
        Paint()..color = tone.on(const Color(0xFFD9BE98)),
      );
    final slab = Paint()
      ..color = tone.on(const Color(0xFFBFA17C))
      ..strokeWidth = 1.4;
    for (var x = (far * p - gone) % 46 - 46; x < w; x += 46) {
      canvas.drawLine(Offset(x + 4, ground - 4), Offset(x, ground + 12), slab);
    }

    if (off > 0) {
      _way(canvas, w, plan.walker - gone - far * (1 - p), p < 1 ? null : off - tall * .6, t);
    }
    if (off < w) {
      canvas
        ..save()
        ..translate(off, 0);
      _place(canvas, t);
      final calling = over ? (1 - m * 1.8).clamp(0.0, 1.0) : 1.0;
      if (calling > 0) {
        _alarm(canvas, Offset(plan.caller, ground + 5 - tall * .76), tall * .42, calling, t);
      }
      final up = over ? 1 - ((m - .55) / .35).clamp(0.0, 1.0) : 1.0;
      paintFigure(
        canvas,
        Offset(plan.caller, ground + 5),
        tall,
        who,
        tone: tone,
        step: math.sin(t * .9) * .035,
        raise: (.8 + .1 * math.sin(t * 7)) * up,
      );
      canvas.restore();
    }
    if (helper case final face? when p > 0 || over) {
      final x = plan.walker + (plan.beside - plan.walker) * m - (over ? 0 : far * (1 - p));
      final torch = tone.night > .25;
      if (torch && m < 1) {
        _beam(canvas, Offset(x + tall * .28, ground + 5 - tall * .375), tone.night * (1 - m));
      }
      paintFigure(
        canvas,
        Offset(x, ground + 5),
        tall,
        face,
        tone: tone,
        step: m == 1 ? math.sin(t * .9 + 2) * .035 : steps,
        raise: torch ? .3 * (1 - m) : 0,
        held: torch ? _torch : null,
      );
    }
    if (over && m > .6) _petals(canvas, w, t, (m - .6) / .4);
  }

  /// A row of buildings in the distance, which passes more slowly than the trees
  /// in front of it.
  void _skyline(Canvas canvas, double w, double scroll) {
    const apart = 214.0;
    for (var i = (scroll / apart).floor() - 1; i * apart - scroll < w; i++) {
      final r = Rect.fromLTWH(
        i * apart - scroll + i % 3 * 22,
        plan.ground - plan.tall * (.86 + i % 2 * .2),
        116,
        plan.tall * 1.1,
      );
      paintBlock(
        canvas,
        r,
        tone,
        Block(
          wall: _walls[i % 4],
          floors: 2 + i % 2,
          bays: 5,
          arches: i.isEven,
          seed: i % 40,
          lit: .7,
        ),
        far: .38,
      );
    }
  }

  /// The way to the place: the gate at [gate], then lamps and trees for as long
  /// as the walk takes. None stands beyond [end], where the place begins. While
  /// the picture still moves over to the helper [end] is null, and the row stops
  /// where the place was when they set out.
  void _way(Canvas canvas, double w, double gate, double? end, double t) {
    final ground = plan.ground, tall = plan.tall, apart = plan.apart;
    final last = ((plan.far - plan.walker - tall * .3) / apart).floor();
    for (var i = math.max(1, (-(gate + tall) / apart).ceil()); gate + i * apart < w + tall; i++) {
      final x = gate + i * apart;
      if (end == null ? i > last : x > end) break;
      switch (i % 4) {
        case 0 || 2:
          paintLamp(canvas, Offset(x, ground - 3), tall * 1.2, tone);
        case 1:
          paintGulmohar(canvas, Offset(x, ground - 5), tall * 1.2, tone, time: t, seed: i % 23);
        default:
          paintTree(canvas, Offset(x, ground - 5), tall * .94, tone, seed: i % 23);
      }
    }
    if (gate > -tall) _gate(canvas, gate);
  }

  void _gate(Canvas canvas, double x) {
    final ground = plan.ground, tall = plan.tall, half = tall * .55;
    final stone = Paint()..color = tone.on(const Color(0xFFE9B08A)),
        beam = Paint()..color = tone.on(const Color(0xFFB4533A));
    for (final s in const [-1.0, 1.0]) {
      canvas.drawRect(
        Rect.fromLTRB(x + s * half - 9, ground - tall * 1.36, x + s * half + 9, ground),
        stone,
      );
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        x - half - 18,
        ground - tall * 1.5,
        x + half + 18,
        ground - tall * 1.34,
        const Radius.circular(5),
      ),
      beam,
    );
  }

  /// The place the call came from.
  void _place(Canvas canvas, double t) {
    final w = plan.size.width, ground = plan.ground, tall = plan.tall;
    paintGulmohar(canvas, Offset(w * .15, ground - 5), tall * 1.25, tone, time: t, seed: 7);
    paintLamp(canvas, Offset(w * .36, ground - 3), tall * 1.2, tone);
    switch (kind) {
      case PlaceKind.sport:
        paintTree(canvas, Offset(w * .94, ground - 5), tall * 1.2, tone, seed: 4);
        paintTree(canvas, Offset(w * .8, ground - 5), tall * .9, tone, seed: 6);
      case PlaceKind.office:
        paintClockTower(canvas, Offset(w * .88, ground - 4), tall * 1.6, tone, hour: hour);
      case PlaceKind.gate:
        _gate(canvas, w * .82);
      case PlaceKind.bus:
        paintBus(
          canvas,
          Rect.fromLTWH(w * .52, ground - tall * .78, w * .56, tall * .78),
          tone,
          color: const Color(0xFFF2B21E),
        );
      default:
        final wall = switch (kind) {
          PlaceKind.hostel => _walls[2],
          PlaceKind.food => const Color(0xFFF1B25F),
          PlaceKind.clinic => const Color(0xFF9ED3BC),
          PlaceKind.library => const Color(0xFFE9C98A),
          PlaceKind.hall => const Color(0xFFD98BA0),
          _ => _walls[0],
        };
        paintBlock(
          canvas,
          Rect.fromLTRB(w * .5, ground - tall * 1.42, w * 1.06, ground - 4),
          tone,
          Block(wall: wall, floors: 3, bays: 5, arches: true, seed: 5, lit: .8),
          time: t,
        );
    }
  }

  /// A pale disc behind a head, so that it stands out from any wall, and the
  /// rings that run out from it.
  void _alarm(Canvas canvas, Offset c, double r, double strength, double t) {
    _rings(canvas, c, r, r * .9, t, strength);
    canvas
      ..drawCircle(c, r, Paint()..color = const Color(0xFFFFF1EC).withValues(alpha: strength))
      ..drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = alarmRed.withValues(alpha: strength),
      );
  }

  void _beam(Canvas canvas, Offset hand, double strength) {
    final long = plan.tall * 1.5, floor = plan.ground + 12;
    canvas.drawPath(
      Path()
        ..moveTo(hand.dx, hand.dy - 2)
        ..lineTo(hand.dx + long, floor - 40)
        ..lineTo(hand.dx + long, floor)
        ..lineTo(hand.dx + long * .22, floor)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(hand, hand + Offset(long, 24), [
          const Color(0xFFFFF1C2).withValues(alpha: .5 * strength),
          const Color(0x00FFF1C2),
        ]),
    );
  }

  static void _torch(Canvas canvas) => canvas
    ..drawRRect(
      RRect.fromLTRBR(-4, -1, 11, 7, const Radius.circular(2)),
      Paint()..color = const Color(0xFF2A2438),
    )
    ..drawRRect(
      RRect.fromLTRBR(9, -3, 15, 9, const Radius.circular(2)),
      Paint()..color = const Color(0xFFFFF1C2),
    );

  void _petals(Canvas canvas, double w, double t, double strength) {
    final d = Dice(9);
    final p = Paint();
    for (var i = 0; i < 16; i++) {
      final f = (t * (.07 + d.unit() * .05) + d.unit()) % 1;
      p.color = const Color(0xFFE5391C).withValues(alpha: math.sin(f * math.pi) * strength);
      final c = Offset(
        w * (.2 + d.unit() * .7) + math.sin(t + i) * 9,
        plan.ground - plan.tall * 1.7 * (1 - f),
      );
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(t + i)
        ..drawOval(const Rect.fromLTWH(-4, -2.4, 8, 4.8), p)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ShotPainter old) =>
      old.plan != plan ||
      old.tone != tone ||
      old.hour != hour ||
      old.kind != kind ||
      old.who != who ||
      old.helper != helper ||
      old.over != over;
}

/// Two rings that run out from [r] by [out], one after the other.
void _rings(Canvas canvas, Offset c, double r, double out, double t, double strength) {
  final ring = Paint()..style = PaintingStyle.stroke;
  for (var i = 0; i < 2; i++) {
    final f = (t * .7 + i / 2) % 1;
    canvas.drawCircle(
      c,
      r + out * f,
      ring
        ..strokeWidth = 5 * (1 - f) + .5
        ..color = const Color(0xFFFF4A3A).withValues(alpha: .85 * (1 - f) * strength),
    );
  }
}

/// Holds the face of whoever called while they are out of the picture, and
/// points to where they are. Rings run out of it.
class _BubblePainter extends CustomPainter {
  _BubblePainter(this.time) : super(repaint: time);
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2, c = Offset(r, r);
    _rings(canvas, c, r, 20, time.value, 1);
    final red = Paint()..color = alarmRed;
    canvas
      ..drawCircle(c, r, red)
      ..drawPath(
        Path()
          ..moveTo(c.dx + r * .7, c.dy - r * .7)
          ..quadraticBezierTo(c.dx + r, c.dy - 4, size.width, c.dy)
          ..quadraticBezierTo(c.dx + r, c.dy + 4, c.dx + r * .7, c.dy + r * .7)
          ..close(),
        red,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => false;
}
