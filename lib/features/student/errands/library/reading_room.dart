import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../../core/core.dart';
import 'room.dart';

String seatName(int seat) => '${'ABCDEF'[seat ~/ LibraryStore.seatsPerRow]}${seat % LibraryStore.seatsPerRow + 1}';

/// How full the room is, the way you would say it.
String roomLine(LibraryStore l) {
  final free = l.seatsTotal - l.seatsTaken;
  if (free == 0) return 'Every seat is taken.';
  final feel = switch (l.seatsTaken / l.seatsTotal) { < .25 => 'Almost empty', < .42 => 'Plenty of room', < .6 => 'About half full', < .85 => 'Filling up', _ => 'Nearly full' };
  return '$feel. ${Fmt.plural(free, 'seat')} free.';
}

/// The reading room from above: three long tables, a lamp at every seat. Lit
/// lamps are taken. Tap a dark one to sit down.
class ReadingRoom extends StatefulWidget {
  const ReadingRoom({super.key});

  @override
  State<ReadingRoom> createState() => _ReadingRoomState();
}

class _ReadingRoomState extends State<ReadingRoom> {
  /// A taken seat that was tapped.
  int? _asked;

  void _tap(int seat) {
    final library = context.campus.library;
    final me = context.me.id;
    if (library.seatOf(me) == seat) return _stand();
    if (library.seats.containsKey(seat)) {
      Buzz.tick(context);
      setState(() => _asked = seat);
      return;
    }
    Buzz.tap(context);
    setState(() => _asked = null);
    library.sit(seat, me);
  }

  void _stand() {
    Buzz.tick(context);
    setState(() => _asked = null);
    context.campus.library.leaveSeat(context.me.id);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final library = context.watch<LibraryStore>();
    final me = context.me;
    final mine = library.seatOf(me.id);
    final light = RoomLight(context.select<CampusClock, double>((c) => (c.hour * 2).floor() / 2), dark: h.dark);
    final line = switch ((_asked, mine)) {
      (final int seat, _) => '${seatName(seat)} is taken. A dark lamp means a free seat.',
      (_, final int seat) => 'You are in ${seatName(seat)}. The lamp is yours until you leave.',
      _ => 'Tap a dark lamp to take the seat.',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(roomLine(library), style: T.lead.size(18).weight(560)),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        // The room runs to both edges of the screen.
        final plan = RoomPlan(box.maxWidth + Gap.page * 2);
        return SizedBox(
          height: plan.size.height,
          child: OverflowBox(
            maxWidth: plan.size.width,
            minWidth: plan.size.width,
            child: Stack(children: [
              Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _RoomPainter(plan, light, {...library.seats}, mine)))),
              Positioned.fill(child: RepaintBoundary(child: IgnorePointer(child: CustomPaint(painter: _ReadersPainter(plan, light, {...library.seats}, mine, Ambient.of(context)))))),
              for (var i = 0; i < library.seatsTotal; i++)
                Positioned.fromRect(
                  rect: plan.reach(i),
                  child: Semantics(
                    button: true,
                    label: 'Seat ${seatName(i)}, ${mine == i ? 'yours' : library.seats.containsKey(i) ? 'taken' : 'free'}',
                    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _tap(i), child: const SizedBox.expand()),
                  ),
                ),
              if (mine != null)
                Positioned.fromRect(
                  rect: Rect.fromCenter(center: plan.chair(mine), width: 40, height: 40),
                  child: IgnorePointer(
                    child: Appear(key: ValueKey(mine), from: Offset(0, mine ~/ LibraryStore.seatsPerRow % 2 == 0 ? -34 : 34), scale: .4, curve: Moves.bouncy, child: FaceAvatar.of(me, size: 40)),
                  ),
                ),
            ]),
          ),
        );
      }),
      const SizedBox(height: 14),
      Swap(child: Text(line, key: ValueKey(line), style: T.body.tint(h.inkSoft))),
      Fold(open: mine != null, child: Padding(padding: const EdgeInsets.only(top: 14), child: CampusButton('Leave the seat', icon: Icons.logout_rounded, tone: Tone.quiet, onTap: _stand))),
    ]);
  }
}

/// Where the furniture stands, for a room [width] pixels wide.
class RoomPlan {
  RoomPlan(this.width) : _cell = (width - _side * 2 - _aisle) / LibraryStore.seatsPerRow;
  final double width;
  final double _cell;

  static const _side = 16.0, _aisle = 14.0, _top = 34.0, _pitch = 134.0, _table = 58.0;

  Size get size => Size(width, _top + _pitch * 3 - 8);

  bool _above(int seat) => seat ~/ LibraryStore.seatsPerRow % 2 == 0;
  double _x(int seat) {
    final n = seat % LibraryStore.seatsPerRow;
    return _side + (n + .5) * _cell + (n >= 4 ? _aisle : 0);
  }

  Rect table(int i) => Rect.fromLTWH(_side - 5, _top + 24 + i * _pitch, width - _side * 2 + 10, _table);
  double _edge(int seat) => _above(seat) ? table(seat ~/ 16).top : table(seat ~/ 16).bottom;

  Offset chair(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? -13 : 13));
  Offset lamp(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? 22 : -22));
  Offset page(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? 9 : -9));

  Rect reach(int seat) => Rect.fromCenter(center: Offset(_x(seat), _edge(seat) + (_above(seat) ? -3 : 3)), width: _cell, height: 62);
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.plan, this.light, this.seats, this.mine);
  final RoomPlan plan;
  final RoomLight light;
  final Map<int, String> seats;
  final int? mine;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final floor = Color.lerp(light.wall, light.wallDeep, .5)!;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, p..color = floor);
    // A runner down the aisle, and light from the windows on the left.
    canvas.drawRect(Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: 30, height: size.height), p..color = Color.lerp(floor, const Color(0xFF07211D), .28)!);
    if (light.lamps < .8) {
      final pale = Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width * .5, 0), [const Color(0xFFFFE9B0).withValues(alpha: .24 * (1 - light.lamps)), const Color(0x00FFE9B0)]);
      for (var y = 6.0; y < size.height; y += 98) {
        for (final dy in const [0.0, 34.0]) {
          canvas.drawPath(Path()..addPolygon([Offset(0, y + dy), Offset(size.width * .5, y + dy + 54), Offset(size.width * .5, y + dy + 80), Offset(0, y + dy + 26)], true), pale);
        }
      }
    }
    for (var i = 0; i < 3; i++) {
      final t = plan.table(i);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(t.translate(0, 6), const Radius.circular(8)), p..color = const Color(0xFF07211D).withValues(alpha: .5))
        ..drawRRect(RRect.fromRectAndRadius(t, const Radius.circular(8)), p..color = light.wood)
        ..drawRRect(RRect.fromRectAndRadius(t.deflate(4), const Radius.circular(5)), p..color = light.woodLight)
        ..drawRect(Rect.fromLTRB(t.left + 4, t.center.dy - 1, t.right - 4, t.center.dy + 1), p..color = light.wood);
    }
    for (var i = 0; i < LibraryStore.seatRows * LibraryStore.seatsPerRow; i++) {
      final taken = seats.containsKey(i);
      final c = plan.chair(i), l = plan.lamp(i);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 27, height: 23), const Radius.circular(8)), p..color = taken ? light.woodDark : Color.lerp(light.wood, floor, .35)!);
      if (taken) {
        final page = plan.page(i);
        final r = i == mine ? 40.0 : 31.0;
        canvas
          ..drawCircle(l, r, Paint()..shader = ui.Gradient.radial(l, r, [const Color(0xFFFFE08A).withValues(alpha: .82), const Color(0x00FFE08A)]))
          ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: page - const Offset(5.5, 0), width: 10.5, height: 12.5), const Radius.circular(1.5)), p..color = const Color(0xFFFFFBF2))
          ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: page + const Offset(5.5, 0), width: 10.5, height: 12.5), const Radius.circular(1.5)), p..color = const Color(0xFFF1E3CB));
      }
    }
    // Banker's lamps: green glass that glows, or does not.
    for (var i = 0; i < LibraryStore.seatRows * LibraryStore.seatsPerRow; i++) {
      final taken = seats.containsKey(i);
      final l = plan.lamp(i);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: l, width: 21, height: 9), const Radius.circular(4.5)), p..color = taken ? const Color(0xFFFFF3C4) : const Color(0xFF23483F))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: l, width: 21, height: 9).deflate(1.6), const Radius.circular(3)), p..color = taken ? const Color(0xFF58C48E) : const Color(0xFF2E6153))
        ..drawCircle(l, 1.5, p..color = light.brass);
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => !mapEquals(old.seats, seats) || old.light != light || old.plan.width != plan.width;
}

/// Everyone reading, from above. Heads nod a little, each in its own time.
class _ReadersPainter extends CustomPainter {
  _ReadersPainter(this.plan, this.light, this.seats, this.mine, this.time) : super(repaint: time);
  final RoomPlan plan;
  final RoomLight light;
  final Map<int, String> seats;
  final int? mine;
  final ValueNotifier<double> time;

  static const _wear = [Color(0xFFE0A100), Color(0xFF2F6FE0), Color(0xFFD65A9E), Color(0xFF1E9E86), Color(0xFFFFF4E2), Color(0xFF6D55D8), Color(0xFFE4602A), Color(0xFFC93A3A)];
  static const _hair = [Color(0xFF241A20), Color(0xFF3B2A26), Color(0xFF16131C), Color(0xFF4F3427)];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final MapEntry(key: i, value: who) in seats.entries) {
      if (i == mine) continue;
      final k = stableHash(who.isEmpty ? '$i' : who);
      final c = plan.chair(i);
      final to = (plan.lamp(i) - c).dy.sign;
      final nod = math.sin(time.value * (.5 + k % 5 * .09) + k % 13) * 1.1;
      final wear = light.on(_wear[k % _wear.length]);
      canvas
        ..drawOval(Rect.fromCenter(center: c, width: 31, height: 18), p..color = wear)
        // Forearms on the table.
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(-11, 8 * to), width: 6, height: 15), const Radius.circular(3)), p)
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(11, 8 * to), width: 6, height: 15), const Radius.circular(3)), p)
        ..drawCircle(c + Offset(0, (3.5 + nod) * to), 8.6, p..color = light.on(_hair[k % _hair.length]));
      if (k % 3 == 0) canvas.drawCircle(c + Offset(0, (-5 + nod) * to), 4.6, p);
    }
  }

  @override
  bool shouldRepaint(_ReadersPainter old) => !mapEquals(old.seats, seats) || old.mine != mine || old.light != light;
}
