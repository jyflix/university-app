import '../../../core/core.dart';
import '../house/house_look.dart';
import '../round/roll_call.dart';
import 'room_look.dart';

/// Every room of the house in a row, one window at a time. Push the wall
/// sideways to go next door.
class RoomScene extends StatelessWidget {
  const RoomScene({
    super.key,
    required this.rooms,
    required this.pages,
    required this.clear,
    required this.onRoom,
  });
  final List<RoomSight> rooms;
  final PageController pages;
  final double clear;
  final ValueChanged<int> onRoom;

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: pages,
    itemCount: rooms.length,
    onPageChanged: onRoom,
    itemBuilder: (context, i) => _Window(rooms[i], clear: clear),
  );
}

class _Window extends StatelessWidget {
  const _Window(this.room, {required this.clear});
  final RoomSight room;
  final double clear;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.campus;
      final l = RoomLayout(box.biggest, clear);
      final tone = SkyTone.at(c.clock.hour, dim: context.hues.dark ? .22 : 0);
      final time = Ambient.of(context);
      final here = [
        for (final (i, p) in room.people.indexed)
          if (room.seen[i]) p,
      ];
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: RoomPainter(
                layout: l,
                tone: tone,
                lit: here.isNotEmpty,
                seed: stableHash(room.no),
                beds: room.people.length,
                time: time,
              ),
            ),
          ),
          for (final (i, p) in here.indexed)
            SceneFigure(
              p.face,
              key: ValueKey(p.id),
              at: l.spot(i, here.length),
              height: l.person * (i == 0 ? 1 : .97),
              seed: stableHash(p.id),
              asleep: RollCall.closedTonight(c),
              label: '${p.first}, in the room',
              onTap: () => context.showPerson(p),
            ),
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: RailPainter(layout: l, tone: tone, time: time),
              ),
            ),
          ),
          if (here.isEmpty)
            Positioned(
              left: l.opening.left + 30,
              right: box.maxWidth - l.opening.right + 30,
              top: l.opening.center.dy - 14,
              child: Center(
                child: _Note(room.people.isEmpty ? 'Nobody lives here' : 'Nobody is in'),
              ),
            ),
        ],
      );
    },
  );
}

/// A note that hangs in the window of an empty room.
class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFFFFFDF6),
        borderRadius: BorderRadius.all(Radius.circular(9)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
        child: Text(text, style: T.label.tint(Hues.slipInk)),
      ),
    ),
  );
}
