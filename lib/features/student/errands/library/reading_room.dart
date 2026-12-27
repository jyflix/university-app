import '../../../../core/core.dart';

/// How full the reading room is, in words and in free seats:
/// `Filling up. 14 seats free.`
String roomLine(LibraryStore l) {
  final free = l.seatsTotal - l.seatsTaken;
  if (free == 0) return 'Every seat is taken.';
  final feel = switch (l.seatsTaken / l.seatsTotal) {
    < .25 => 'Almost empty',
    < .42 => 'Plenty of room',
    < .6 => 'About half full',
    < .85 => 'Filling up',
    _ => 'Nearly full',
  };
  return '$feel. ${Fmt.plural(free, 'seat')} free.';
}

/// The reading room from above, with a lamp at every seat. The student takes a
/// free seat by tapping its dark lamp, and leaves it by tapping it once more or
/// with the button below.
class ReadingRoom extends StatefulWidget {
  const ReadingRoom({super.key});

  @override
  State<ReadingRoom> createState() => _ReadingRoomState();
}

class _ReadingRoomState extends State<ReadingRoom> {
  /// The seat that was tapped although somebody sits there. The line below the
  /// picture then says that it is taken.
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
    final line = switch ((_asked, mine)) {
      (final int seat, _) => '${seatName(seat)} is taken. A dark lamp means a free seat.',
      (_, final int seat) => 'You are in ${seatName(seat)}. The lamp is yours until you leave.',
      _ => 'Tap a dark lamp to take the seat.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(roomLine(library), style: T.lead.size(18).weight(560)),
        const SizedBox(height: 14),
        ReadingRoomPicture(
          seats: library.seats,
          mine: mine,
          me: me,
          onTap: _tap,
          labelOf: (i) =>
              'Seat ${seatName(i)}, ${mine == i
                  ? 'yours'
                  : library.seats.containsKey(i)
                  ? 'taken'
                  : 'free'}',
        ),
        const SizedBox(height: 14),
        Swap(
          child: Text(line, key: ValueKey(line), style: T.body.tint(h.inkSoft)),
        ),
        Fold(
          open: mine != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: CampusButton(
              'Leave the seat',
              icon: Icons.logout_rounded,
              tone: Tone.quiet,
              onTap: _stand,
            ),
          ),
        ),
      ],
    );
  }
}
