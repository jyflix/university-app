import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'waiting_person.dart';

/// The corridor at Neem House. Whoever waits sits on the bench with their
/// token, the next one closest to the door, and everybody moves up when
/// somebody goes in.
class BenchScene extends StatefulWidget {
  const BenchScene({super.key, required this.clear, this.mine, this.onSit});

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// The visit of whoever looks at the scene, or null when they have none.
  final Visit? mine;

  /// Called when I sit down. Null when I cannot: I am on the bench already, or
  /// have no booking for today.
  final VoidCallback? onSit;

  @override
  State<BenchScene> createState() => _BenchSceneState();
}

class _BenchSceneState extends State<BenchScene> with SingleTickerProviderStateMixin {
  /// Carries me back to the entrance when I let go too early.
  late final AnimationController _back = AnimationController.unbounded(vsync: this)
    ..addListener(() => setState(() => _pull = _from * (1 - _back.value)));
  Offset _pull = Offset.zero, _from = Offset.zero;
  bool _held = false;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final people = context.campus.people;
    final light = IndoorLight.of(context);
    final mine = widget.mine;
    final inside = health.inRoom;
    final waiting = health.queue;
    // With a long queue, the end of the bench I sit on is the one to see.
    final myTurn = waiting.indexWhere((v) => v.id == mine?.id);
    final skip = math.max(0, (myTurn < 0 ? 4 : myTurn + 1) - 4);
    final line = waiting.skip(skip).take(5).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final room = _Room(
          size,
          widget.clear,
          math.max(4, line.length + (widget.onSit == null ? 0 : 1)),
        );
        final seat = room.seat(math.min(line.length, room.seats - 1));
        final door = Offset(room.door.center.dx, room.bench);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: LivePaint(
                of: (
                  light,
                  room,
                  inside?.id,
                  inside?.id == mine?.id,
                  people.persona(Role.health).face,
                ),
                (canvas, size, time) => _CorridorBrush(canvas, room, light, time).paint(
                  taken: inside != null && inside.id != mine?.id,
                  doctor: people.persona(Role.health).face,
                ),
              ),
            ),
            Positioned.fromRect(rect: room.sign, child: _Sign(inside?.token)),
            if (widget.onSit != null)
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: seat.translate(0, -room.pitch * .5),
                  width: room.pitch * .92,
                  height: room.pitch * 1.1,
                ),
                child: _FreeSeat(near: _held && _close(seat, room)),
              ),
            for (final v in [?inside, ...line])
              WaitingPerson(
                key: ValueKey(v.id),
                person: people.byId(v.personId),
                token: v.token,
                at: v == inside ? door : room.seat(line.indexOf(v)),
                width: room.pitch,
                gone: v == inside,
                me: v.id == mine?.id,
              ),
            if (widget.onSit != null)
              _me(context, room, seat, people.byId(mine!.personId), mine.token),
          ],
        );
      },
    );
  }

  Offset _start(_Room room) =>
      Offset(room.size.width - room.pitch * .62, room.size.height + room.pitch * .18);

  bool _close(Offset seat, _Room room) =>
      (_start(room) + _pull - seat).dx.abs() < room.pitch * .8 && _pull.dx < -20;

  Widget _me(BuildContext context, _Room room, Offset seat, Person who, int token) {
    final width = room.pitch * 1.32;
    final at = _start(room) + _pull;
    return Positioned(
      left: at.dx - width / 2,
      top: at.dy - width,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _back.stop();
          Buzz.tick(context);
          setState(() => _held = true);
        },
        onHorizontalDragUpdate: (d) => setState(() => _pull += d.delta),
        onHorizontalDragCancel: () => setState(() => _held = false),
        onHorizontalDragEnd: (d) {
          setState(() => _held = false);
          if (_close(seat, room)) {
            Buzz.thud(context);
            _pull = Offset.zero;
            widget.onSit!();
          } else {
            _from = _pull;
            context.calm
                ? setState(() => _pull = Offset.zero)
                : _back.animateWith(
                    SpringSimulation(
                      const SpringDescription(mass: 1, stiffness: 190, damping: 17),
                      0,
                      1,
                      0,
                    ),
                  );
          }
        },
        child: SizedBox(
          width: width,
          height: width,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomPaint(size: Size.square(width), painter: BustPainter(who.face, token)),
              if (!_held && _pull == Offset.zero)
                Positioned(left: -30, top: width * .3, child: const _Nudge()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where everything in the corridor stands, worked out from the space below
/// the headline.
@immutable
class _Room {
  _Room(this.size, this.clear, this.seats);
  final Size size;
  final double clear;
  final int seats;

  double get floor => size.height - 52;
  late final double _left = size.width * .335;
  late final double pitch = math.min((size.width - _left - 6) / seats, 78);

  /// Height of the seat of the bench.
  double get bench => floor - 24;
  Offset seat(int i) => Offset(_left + pitch * (i + .5), bench + 6);
  Rect get door =>
      Rect.fromLTRB(size.width * .045, math.max(clear + 40, floor - 164), size.width * .285, floor);
  Rect get sign => Rect.fromLTWH(door.left, door.top - 27, door.width, 22);
  Rect get benchBox => Rect.fromLTRB(_left - 4, bench, size.width + 10, floor + 6);

  /// The window in the wall above the heads, or null when the headline leaves
  /// no room for it.
  Rect? get window {
    final r = Rect.fromLTRB(size.width * .4, clear + 18, size.width * .86, bench - pitch - 14);
    return r.height < 26 ? null : r;
  }

  @override
  bool operator ==(Object other) =>
      other is _Room && other.size == size && other.clear == clear && other.seats == seats;

  @override
  int get hashCode => Object.hash(size, clear, seats);
}

class _CorridorBrush {
  _CorridorBrush(this.c, this.room, this.light, this.t);
  final Canvas c;
  final _Room room;
  final IndoorLight light;
  final double t;

  void paint({required bool taken, required Face doctor}) {
    final size = room.size;
    final p = Paint();
    c
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFDDF3E4)))
      ..drawRect(
        Rect.fromLTRB(0, room.bench - 34, size.width, room.floor),
        p..color = light.wall(const Color(0xFF9ED8B9)),
      )
      ..drawRect(
        Rect.fromLTRB(0, room.bench - 37, size.width, room.bench - 33),
        p..color = light.wall(const Color(0xFF5DAE89)),
      )
      ..drawRect(
        Rect.fromLTRB(0, room.floor, size.width, size.height),
        p..color = light.wall(const Color(0xFFEFE0C8)),
      );
    // Checkered floor.
    final dark = Paint()..color = light.wall(const Color(0xFFDCC7A8));
    const tile = 34.0;
    for (var r = 0; r < 2; r++) {
      final top = room.floor + r * 20.0;
      for (var i = r; i * tile < size.width + 40; i += 2) {
        final x = i * tile - 12;
        c.drawPath(
          Path()
            ..moveTo(x, top)
            ..lineTo(x + tile, top)
            ..lineTo(x + tile - 5, top + 20)
            ..lineTo(x - 5, top + 20)
            ..close(),
          dark,
        );
      }
    }
    c.drawRect(
      Rect.fromLTRB(0, room.floor - 6, size.width, room.floor),
      p..color = light.wall(const Color(0xFFFFF4E2)),
    );
    if (room.window case final w?) _window(w);
    _door(taken, doctor);
    _bench();
  }

  /// The window, and outside it the neem tree that gave the house its name.
  void _window(Rect w) {
    c
      ..drawRRect(
        RRect.fromRectAndRadius(w.inflate(5), const Radius.circular(6)),
        Paint()..color = light.on(const Color(0xFFFFF9EF)),
      )
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(w, const Radius.circular(3)))
      ..drawRect(
        w,
        Paint()..color = light.night ? const Color(0xFF1C2350) : const Color(0xFFAEDCF2),
      );
    if (light.night) {
      c.drawCircle(Offset(w.right - 26, w.top + 16), 8, Paint()..color = const Color(0xFFFFF0C4));
    }
    final sway = math.sin(t * .7) * 3;
    final twig = Paint()
      ..color = light.wall(const Color(0xFF7A5A42))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var b = 0; b < 4; b++) {
      final from = Offset(w.left + w.width * (.05 + b * .3), w.top - 6);
      final to = from + Offset(24 + sway * (1 + b % 2 * .6), w.height * (.62 + (b % 3) * .14));
      c.drawLine(from, to, twig);
      for (var i = 1; i < 6; i++) {
        final o = Offset.lerp(from, to, i / 5)!;
        for (final s in const [-1.0, 1.0]) {
          c
            ..save()
            ..translate(o.dx, o.dy)
            ..rotate(s * 1.0 - .35 + sway * .02)
            ..drawOval(
              Rect.fromCenter(center: const Offset(0, 9), width: 6.5, height: 18),
              Paint()
                ..color = light.on(i.isEven ? const Color(0xFF3F9A5B) : const Color(0xFF62B36B)),
            )
            ..restore();
        }
      }
    }
    c.restore();
    final bar = Paint()
      ..color = light.on(const Color(0xFFFFF9EF))
      ..strokeWidth = 3.4;
    for (final f in const [1 / 3, 2 / 3]) {
      c.drawLine(Offset(w.left + w.width * f, w.top), Offset(w.left + w.width * f, w.bottom), bar);
    }
    c.drawRRect(
      RRect.fromLTRBR(
        w.left - 10,
        w.bottom + 3,
        w.right + 10,
        w.bottom + 9,
        const Radius.circular(2),
      ),
      Paint()..color = light.on(const Color(0xFFE6D3B8)),
    );
  }

  void _door(bool taken, Face doctor) {
    final d = room.door;
    c
      ..drawRRect(
        RRect.fromRectAndCorners(
          d.inflate(6),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        ),
        Paint()..color = light.on(const Color(0xFFFFF9EF)),
      )
      ..save()
      ..clipRect(d)
      ..drawRect(d, Paint()..color = const Color(0xFFFFE9B8));
    if (taken) {
      c.drawRect(d, Paint()..color = light.on(const Color(0xFF2E8B67)));
      final pane = Rect.fromLTRB(
        d.left + d.width * .2,
        d.top + d.height * .1,
        d.right - d.width * .2,
        d.top + d.height * .48,
      );
      c
        ..drawRRect(
          RRect.fromRectAndRadius(pane, const Radius.circular(4)),
          Paint()..color = const Color(0xFFFFEFC6),
        )
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(pane, const Radius.circular(4)));
      // Two shadows on frosted glass, talking.
      final shade = Paint()..color = const Color(0xFFE2C58F);
      for (final (x, nod) in [
        (pane.left + pane.width * .26, math.sin(t * 1.4)),
        (pane.right - pane.width * .2, math.sin(t * 1.1 + 2)),
      ]) {
        c
          ..drawCircle(Offset(x, pane.bottom - 22 + nod), 8, shade)
          ..drawOval(
            Rect.fromCenter(center: Offset(x, pane.bottom + 2), width: 28, height: 28),
            shade,
          );
      }
      c
        ..restore()
        ..drawCircle(
          Offset(d.right - 9, d.top + d.height * .58),
          3.6,
          Paint()..color = light.on(const Color(0xFFF2C14E)),
        );
    } else {
      // Open: the doctor looks out.
      final desk = Rect.fromLTRB(d.left, d.bottom - d.height * .3, d.right, d.bottom);
      final s = d.width * .82;
      c
        ..drawRect(
          Rect.fromLTRB(d.left, d.bottom - d.height * .12, d.right, d.bottom),
          Paint()..color = const Color(0xFFE9CF9F),
        )
        ..save()
        ..translate(d.center.dx - s / 2 + 4, desk.top - s + 6)
        ..scale(s / 100);
      paintFace(c, doctor);
      c
        ..restore()
        ..drawRect(desk, Paint()..color = const Color(0xFFC58A56))
        ..drawRect(
          Rect.fromLTWH(desk.left, desk.top, desk.width, 6),
          Paint()..color = const Color(0xFFDDA46D),
        )
        // The door, swung into the room.
        ..drawPath(
          Path()
            ..moveTo(d.left, d.top)
            ..lineTo(d.left + 13, d.top + 9)
            ..lineTo(d.left + 13, d.bottom + 2)
            ..lineTo(d.left, d.bottom)
            ..close(),
          Paint()..color = light.on(const Color(0xFF2E8B67)),
        );
    }
    c.restore();
  }

  void _bench() {
    final b = room.benchBox;
    final wood = Paint()..color = light.on(const Color(0xFFD6965E));
    final leg = Paint()..color = light.on(const Color(0xFF8F5833));
    for (final x in [b.left + 14, b.left + b.width * .52]) {
      c.drawRect(Rect.fromLTWH(x, b.top + 6, 6, b.height - 4), leg);
    }
    c
      ..drawRRect(
        RRect.fromLTRBR(b.left, b.top - 26, b.right, b.top - 15, const Radius.circular(4)),
        wood,
      )
      ..drawRRect(
        RRect.fromLTRBR(b.left, b.top, b.right, b.top + 9, const Radius.circular(4)),
        wood,
      );
  }
}

/// The lit sign over the door.
class _Sign extends StatelessWidget {
  const _Sign(this.token);
  final int? token;

  @override
  Widget build(BuildContext context) => Semantics(
    label: token == null ? 'Room 1 is free' : 'Token $token is in room 1',
    child: ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF143B2C),
          borderRadius: BorderRadius.circular(5),
        ),
        child: MediaQuery.withNoTextScaling(
          child: Center(
            child: FittedBox(
              child: Swap(
                alignment: Alignment.center,
                child: Text(
                  token == null ? 'Room 1' : 'Now $token',
                  key: ValueKey(token),
                  style: T.figureSmall.tint(
                    token == null ? const Color(0xFF9FF0C6) : const Color(0xFFFFC46B),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The gap on the bench that is meant for me.
class _FreeSeat extends StatelessWidget {
  const _FreeSeat({required this.near});
  final bool near;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LivePaint(of: (near, context.hues.dark), (canvas, size, time) {
      final breathe = near ? 1.0 : .78 + .22 * math.sin(time * 2.4);
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = near ? 3 : 2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF).withValues(alpha: breathe);
      final outline = Path()
        ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)));
      canvas.drawPath(outline, Paint()..color = Color.fromRGBO(255, 255, 255, near ? .5 : .2));
      for (final m in outline.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 13) {
          canvas.drawPath(m.extractPath(d, d + 7), edge);
        }
      }
    }),
  );
}

/// An arrow towards the bench. It is gone while you drag yourself there.
class _Nudge extends StatelessWidget {
  const _Nudge();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Sway(
      slide: (t) => Offset(-4 - 4 * math.sin(t * 3), 0),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: context.hues.bloom,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.4),
        ),
        child: Icon(Icons.arrow_back_rounded, size: 18, color: context.hues.onBloom),
      ),
    ),
  );
}
