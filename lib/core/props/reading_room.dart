import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../core.dart';

/// The name of a seat, such as `B4`: the row and the place in it. Seats are
/// counted from 0.
String seatName(int seat) =>
    '${'ABCDEF'[seat ~/ LibraryStore.seatsPerRow]}${seat % LibraryStore.seatsPerRow + 1}';

/// The reading room of Peepal Library from above: three long tables with a
/// lamp at every seat. Where a lamp is lit, the seat is taken. The picture runs
/// from edge to edge of the screen, over the side margins of its page.
class ReadingRoomPicture extends StatelessWidget {
  const ReadingRoomPicture({
    super.key,
    required this.seats,
    required this.onTap,
    required this.labelOf,
    this.mine,
    this.me,
    this.lamps = const [1, 1, 1],
  });

  /// The seats that are taken, and who has each.
  final Map<int, String> seats;
  final ValueChanged<int> onTap;

  /// What a screen reader says for a seat.
  final String Function(int seat) labelOf;

  /// The seat that [me] has. Their face is shown there.
  final int? mine;
  final Person? me;

  /// How far the lamps of each table are on, 0 to 1.
  final List<double> lamps;

  @override
  Widget build(BuildContext context) {
    final light = LibraryLight(
      context.select<CampusClock, double>((c) => (c.hour * 2).floor() / 2),
      dark: context.hues.dark,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final plan = _RoomPlan(box.maxWidth + Gap.page * 2);
        return SizedBox(
          height: plan.size.height,
          child: OverflowBox(
            maxWidth: plan.size.width,
            minWidth: plan.size.width,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _RoomPainter(plan, light, {...seats}, mine, lamps)),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ReadersPainter(
                          plan,
                          light,
                          {...seats},
                          mine,
                          lamps,
                          Ambient.of(context),
                        ),
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < LibraryStore.seatRows * LibraryStore.seatsPerRow; i++)
                  Positioned.fromRect(
                    rect: plan.reach(i),
                    child: Semantics(
                      button: true,
                      label: labelOf(i),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(i),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                if ((mine, me) case (final seat?, final who?))
                  Positioned.fromRect(
                    rect: Rect.fromCenter(center: plan.chair(seat), width: 40, height: 40),
                    child: IgnorePointer(
                      child: Appear(
                        key: ValueKey(seat),
                        from: Offset(0, seat ~/ LibraryStore.seatsPerRow % 2 == 0 ? -34 : 34),
                        scale: .4,
                        curve: Moves.bouncy,
                        child: FaceAvatar.of(who, size: 40),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Where the furniture stands, for a room [width] pixels wide.
class _RoomPlan {
  _RoomPlan(this.width) : _cell = (width - _side * 2 - _aisle) / LibraryStore.seatsPerRow;
  final double width;
  final double _cell;

  static const _side = 16.0, _aisle = 14.0, _top = 34.0, _pitch = 134.0, _table = 58.0;

  Size get size => Size(width, _top + _pitch * 3 - 8);

  bool _above(int seat) => seat ~/ LibraryStore.seatsPerRow % 2 == 0;
  double _x(int seat) {
    final n = seat % LibraryStore.seatsPerRow;
    return _side + (n + .5) * _cell + (n >= 4 ? _aisle : 0);
  }

  Rect table(int i) =>
      Rect.fromLTWH(_side - 5, _top + 24 + i * _pitch, width - _side * 2 + 10, _table);

  /// The strip of floor a table stands on, from edge to edge.
  Rect band(int i) => Rect.fromLTRB(
    0,
    i == 0 ? 0 : table(i).top - 38,
    width,
    i == 2 ? size.height : table(i).bottom + 38,
  );
  double _edge(int seat) => _above(seat) ? table(seat ~/ 16).top : table(seat ~/ 16).bottom;

  Offset chair(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? -13 : 13));
  Offset lamp(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? 22 : -22));
  Offset page(int seat) => Offset(_x(seat), _edge(seat) + (_above(seat) ? 9 : -9));

  Rect reach(int seat) => Rect.fromCenter(
    center: Offset(_x(seat), _edge(seat) + (_above(seat) ? -3 : 3)),
    width: _cell,
    height: 62,
  );
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.plan, this.light, this.seats, this.mine, this.lamps);
  final _RoomPlan plan;
  final LibraryLight light;
  final Map<int, String> seats;
  final int? mine;
  final List<double> lamps;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final floor = Color.lerp(light.wall, light.wallDeep, .5)!;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, p..color = floor);
    // A runner down the aisle, and light from the windows on the left.
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 30,
        height: size.height,
      ),
      p..color = Color.lerp(floor, const Color(0xFF07211D), .28)!,
    );
    if (light.lamps < .8) {
      final pale = Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width * .5, 0), [
          const Color(0xFFFFE9B0).withValues(alpha: .24 * (1 - light.lamps)),
          const Color(0x00FFE9B0),
        ]);
      for (var y = 6.0; y < size.height; y += 98) {
        for (final dy in const [0.0, 34.0]) {
          canvas.drawPath(
            Path()..addPolygon([
              Offset(0, y + dy),
              Offset(size.width * .5, y + dy + 54),
              Offset(size.width * .5, y + dy + 80),
              Offset(0, y + dy + 26),
            ], true),
            pale,
          );
        }
      }
    }
    for (var i = 0; i < 3; i++) {
      final t = plan.table(i);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(t.translate(0, 6), const Radius.circular(8)),
          p..color = const Color(0xFF07211D).withValues(alpha: .5),
        )
        ..drawRRect(RRect.fromRectAndRadius(t, const Radius.circular(8)), p..color = light.wood)
        ..drawRRect(
          RRect.fromRectAndRadius(t.deflate(4), const Radius.circular(5)),
          p..color = light.woodLight,
        )
        ..drawRect(
          Rect.fromLTRB(t.left + 4, t.center.dy - 1, t.right - 4, t.center.dy + 1),
          p..color = light.wood,
        );
    }
    for (var i = 0; i < LibraryStore.seatRows * LibraryStore.seatsPerRow; i++) {
      final taken = seats.containsKey(i);
      final c = plan.chair(i), l = plan.lamp(i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 27, height: 23),
          const Radius.circular(8),
        ),
        p..color = taken ? light.woodDark : Color.lerp(light.wood, floor, .35)!,
      );
      if (taken) {
        final page = plan.page(i);
        final r = i == mine ? 40.0 : 31.0;
        canvas
          ..drawCircle(
            l,
            r,
            Paint()
              ..shader = ui.Gradient.radial(l, r, [
                const Color(0xFFFFE08A).withValues(alpha: .82 * lamps[i ~/ 16]),
                const Color(0x00FFE08A),
              ]),
          )
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: page - const Offset(5.5, 0), width: 10.5, height: 12.5),
              const Radius.circular(1.5),
            ),
            p..color = const Color(0xFFFFFBF2),
          )
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: page + const Offset(5.5, 0), width: 10.5, height: 12.5),
              const Radius.circular(1.5),
            ),
            p..color = const Color(0xFFF1E3CB),
          );
      }
    }
    // Banker's lamps: green glass that glows, or does not.
    for (var i = 0; i < LibraryStore.seatRows * LibraryStore.seatsPerRow; i++) {
      final on = seats.containsKey(i) ? lamps[i ~/ 16] : 0.0;
      final l = plan.lamp(i);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: l, width: 21, height: 9),
            const Radius.circular(4.5),
          ),
          p..color = Color.lerp(const Color(0xFF23483F), const Color(0xFFFFF3C4), on)!,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: l, width: 21, height: 9).deflate(1.6),
            const Radius.circular(3),
          ),
          p..color = Color.lerp(const Color(0xFF2E6153), const Color(0xFF58C48E), on)!,
        )
        ..drawCircle(l, 1.5, p..color = light.brass);
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) =>
      !mapEquals(old.seats, seats) ||
      old.light != light ||
      old.plan.width != plan.width ||
      !listEquals(old.lamps, lamps);
}

/// Everyone reading, from above. Heads nod a little, each in its own time.
class _ReadersPainter extends CustomPainter {
  _ReadersPainter(this.plan, this.light, this.seats, this.mine, this.lamps, this.time)
    : super(repaint: time);
  final _RoomPlan plan;
  final LibraryLight light;
  final Map<int, String> seats;
  final int? mine;
  final List<double> lamps;
  final ValueNotifier<double> time;

  static const _wear = [
    Color(0xFFE0A100),
    Color(0xFF2F6FE0),
    Color(0xFFD65A9E),
    Color(0xFF1E9E86),
    Color(0xFFFFF4E2),
    Color(0xFF6D55D8),
    Color(0xFFE4602A),
    Color(0xFFC93A3A),
  ];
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
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + Offset(-11, 8 * to), width: 6, height: 15),
            const Radius.circular(3),
          ),
          p,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + Offset(11, 8 * to), width: 6, height: 15),
            const Radius.circular(3),
          ),
          p,
        )
        ..drawCircle(
          c + Offset(0, (3.5 + nod) * to),
          8.6,
          p..color = light.on(_hair[k % _hair.length]),
        );
      if (k % 3 == 0) canvas.drawCircle(c + Offset(0, (-5 + nod) * to), 4.6, p);
    }
    // A table whose lamps are out lies in the dark, and its readers with it.
    for (final (i, on) in lamps.indexed) {
      if (on < 1) {
        canvas.drawRect(
          plan.band(i),
          p..color = const Color(0xFF07150F).withValues(alpha: .62 * (1 - on)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ReadersPainter old) =>
      !mapEquals(old.seats, seats) ||
      old.mine != mine ||
      old.light != light ||
      !listEquals(old.lamps, lamps);
}
