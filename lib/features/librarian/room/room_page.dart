import 'dart:async';

import '../../../core/core.dart';
import '../library_words.dart';
import 'night_cat.dart';

/// The reading room from above: who sits where, the lamps, and closing time.
class RoomPage extends StatefulWidget {
  const RoomPage({super.key});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> with SingleTickerProviderStateMixin {
  static const _closing = 'Library closes in 15 minutes';
  static const _tables = LibraryStore.seatRows ~/ 2, _seats = LibraryStore.seatsPerRow * 2;

  /// Which lamps are on, one entry for each table, kept for each library as
  /// long as the app runs. Lamps that were turned off are still off when
  /// somebody comes back to the room.
  static final _switches = Expando<List<bool>>();

  /// The seat that was touched, or null.
  int? _asked;

  late List<bool> _on = _switches[context.campus.library] ?? List.filled(_tables, true);

  /// How bright the lamps of each table are, 0 to 1, and how bright they were
  /// when the last switch was touched.
  late List<double> _lamps = [for (final on in _on) on ? 1 : 0];
  late List<double> _from = _lamps;
  late final _dim = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))
    ..addListener(_glow);
  bool _shutting = false;
  final _scroll = PageScroll();

  @override
  void dispose() {
    _scroll.dispose();
    _dim.dispose();
    super.dispose();
  }

  void _glow() {
    final t = Curves.easeInOut.transform(_dim.value);
    setState(
      () =>
          _lamps = [for (var i = 0; i < _tables; i++) _from[i] + ((_on[i] ? 1 : 0) - _from[i]) * t],
    );
  }

  void _switch(int table, bool on) =>
      _set([for (var i = 0; i < _tables; i++) i == table ? on : _on[i]]);

  void _set(List<bool> on) {
    Buzz.tap(context);
    _from = _lamps;
    _on = _switches[context.campus.library] = on;
    if (context.calm) {
      _dim.value = 1;
      _glow();
    } else {
      unawaited(_dim.forward(from: 0));
    }
  }

  void _free(int seat) {
    Buzz.tap(context);
    context.campus.library.freeSeat(seat);
  }

  /// Scrolls up to the picture. The switches for the whole room are far below
  /// it, and whoever uses one wants to see what happens.
  Future<void> _look() async {
    if (_scroll.offset < 40) return;
    if (context.calm) return _scroll.jumpTo(0);
    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _open() async {
    await _look();
    if (mounted) _set(List.filled(_tables, true));
  }

  /// Closes the room table by table: the lamps go out and the seats are freed.
  /// Asks first when somebody is still there.
  Future<void> _lightsOut() async {
    final library = context.campus.library;
    final n = library.seatsTaken;
    if (n > 0 &&
        !await confirm(
          context,
          title: 'Lights out',
          line:
              '${n == 1 ? 'One reader is' : '$n readers are'} still here. Their seats are freed for tomorrow.',
          yes: 'Turn them off',
          no: 'Not yet',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _shutting = true;
      _asked = null;
    });
    await _look();
    if (!mounted) return;
    for (var t = 0; t < _tables; t++) {
      _switch(t, false);
      await Future<void>.delayed(context.motion(const Duration(milliseconds: 780)));
      if (!mounted) return;
      for (final seat in [
        for (final s in library.seats.keys)
          if (s ~/ _seats == t) s,
      ]) {
        library.freeSeat(seat);
      }
    }
    setState(() => _shutting = false);
  }

  static String _feel(int taken, int total) => switch (taken / total) {
    0 => 'Nobody here',
    < .25 => 'Almost empty',
    < .42 => 'Plenty of room',
    < .6 => 'About half full',
    < .85 => 'Filling up',
    < 1 => 'Nearly full',
    _ => 'Every seat is taken',
  };

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final campus = context.campus;
    final library = context.watch<LibraryStore>();
    final now = context.watchNow();
    final dark = !_on.contains(true);
    final posted = context
        .watch<BoardStore>()
        .notices
        .where((n) => n.title == _closing && sameDay(n.at, now))
        .firstOrNull;
    final asked = _asked, shut = dark && library.seatsTaken == 0;
    return CampusPage(
      title: 'Reading room',
      controller: _scroll,
      children: [
        Text(switch (library.seatsTaken) {
          0 when dark => 'Closed for the night.',
          1 when dark => 'One person is reading in the dark.',
          final n when dark => '$n people are reading in the dark.',
          final n => '${_feel(n, library.seatsTotal)}. $n of ${library.seatsTotal} seats taken.',
        }, style: T.lead.size(18).weight(560)),
        const SizedBox(height: 14),
        Stack(
          clipBehavior: Clip.none,
          children: [
            ReadingRoomPicture(
              seats: library.seats,
              lamps: _lamps,
              onTap: (i) {
                Buzz.tick(context);
                setState(() => _asked = _asked == i ? null : i);
              },
              labelOf: (i) =>
                  'Seat ${seatName(i)}, ${library.seats.containsKey(i) ? _name(campus, library.seats[i]!) : 'free'}',
            ),
            // The picture runs over the side margins, and so does the cat.
            Positioned(
              left: -Gap.page,
              right: -Gap.page,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: ClipRect(
                  child: NightCat(here: shut && !_shutting, dark: 1 - _lamps[_tables ~/ 2]),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Swap(
          child: KeyedSubtree(
            key: ValueKey((asked, library.seats[asked])),
            child: asked == null
                ? Text(
                    shut
                        ? 'The lamps are out and the cat has the room.'
                        : 'Touch a seat to see who is in it.',
                    style: T.body.tint(h.inkSoft),
                  )
                : _Seat(
                    asked,
                    campus.people.find(library.seats[asked]),
                    taken: library.seats.containsKey(asked),
                    onFree: () => _free(asked),
                  ),
          ),
        ),
        const SectionHead('Lamps'),
        for (var t = 0; t < _tables; t++)
          SwitchRow(
            title: 'Rows ${'ABCDEF'[t * 2]} and ${'ABCDEF'[t * 2 + 1]}',
            sub: switch (library.seats.keys.where((s) => s ~/ _seats == t).length) {
              0 => 'Nobody there',
              final n => Fmt.plural(n, 'reader'),
            },
            value: _on[t],
            onChanged: _shutting ? null : (v) => _switch(t, v),
            rule: t < _tables - 1,
          ),
        const SectionHead('Closing'),
        if (posted == null) ...[
          Text(
            'Tells the whole campus, so that nobody is halfway through a chapter.',
            style: T.body.tint(h.inkSoft),
          ),
          const SizedBox(height: 14),
          CampusButton(
            'Say we close in 15 minutes',
            icon: Icons.campaign_rounded,
            onTap: () => _tell(context),
          ),
        ] else
          CampusRow(
            leading: const GlyphDisc(Icons.campaign_rounded),
            title: 'Everyone has been told',
            sub: 'Posted ${Fmt.dayTimeIn(posted.at, now)}',
            onTap: () => context.openLink(AppLink(LinkKind.notice, posted.id)),
            rule: false,
          ),
        const SizedBox(height: 10),
        if (dark && !_shutting)
          CampusButton(
            'Open the room again',
            icon: Icons.light_mode_rounded,
            tone: Tone.quiet,
            onTap: () => unawaited(_open()),
          )
        else
          CampusButton(
            'Lights out',
            icon: Icons.nightlight_round,
            tone: Tone.quiet,
            onTap: _shutting ? null : () => unawaited(_lightsOut()),
          ),
      ],
    );
  }

  void _tell(BuildContext context) {
    final now = context.campus.clock.now;
    context.campus.board.post(
      title: _closing,
      body:
          'The reading room closes at ${Fmt.time(now.add(const Duration(minutes: 15)))}. Books can go home with you until then.',
      byId: context.me.id,
      kind: NoticeKind.general,
      audience: const {Role.student, Role.teacher},
    );
    Buzz.thud(context);
    say(context, 'Posted to the notice board', icon: Icons.campaign_rounded, paper: Paper.mint);
  }

  static String _name(Campus campus, String id) => campus.people.find(id)?.name ?? 'a guest';
}

/// Who sits in one seat, and what can be done about it.
class _Seat extends StatelessWidget {
  const _Seat(this.seat, this.who, {required this.taken, required this.onFree});
  final int seat;
  final Person? who;
  final bool taken;
  final VoidCallback onFree;

  @override
  Widget build(BuildContext context) {
    final who = this.who;
    if (!taken) return Text('${seatName(seat)} is free.', style: T.body.tint(context.hues.inkSoft));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampusRow(
          leading: who == null ? const GlyphDisc(Icons.person_outline_rounded) : FaceAvatar.of(who),
          title: who?.name ?? 'A guest',
          sub:
              'In ${seatName(seat)}. ${who == null ? 'Signed in at the door' : readerLine(context.campus, who)}',
          rule: false,
          onTap: who == null ? null : () => context.showPerson(who),
        ),
        const SizedBox(height: 4),
        CampusButton(
          'Free ${seatName(seat)}',
          tone: Tone.quiet,
          icon: Icons.event_seat_outlined,
          onTap: onFree,
        ),
        const SizedBox(height: 8),
        Text(
          'For a seat someone has left without saying so.',
          style: T.small.tint(context.hues.inkSoft),
        ),
      ],
    );
  }
}
