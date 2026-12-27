import 'dart:math' as math;

import '../../../../core/core.dart';
import '../map/campus_life.dart';
import 'door_page.dart';
import 'poster.dart';
import 'torn_ticket.dart';

/// One event: the poster, when and where, who is going, and your ticket.
class EventPage extends StatefulWidget {
  const EventPage(this.id, {super.key});
  final String id;

  @override
  State<EventPage> createState() => _EventPageState();
}

enum _Ticket { none, printing, held, tearing }

class _EventPageState extends State<EventPage> {
  final _scroll = PageScroll();
  final _slot = GlobalKey();
  _Ticket _ticket = _Ticket.none;

  @override
  void initState() {
    super.initState();
    final e = _event;
    if (e != null && e.going.contains(context.me.id)) _ticket = _Ticket.held;
  }

  CampusEvent? get _event =>
      context.campus.board.events.where((e) => e.id == widget.id).firstOrNull;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go() {
    context.campus.board.toggleGoing(widget.id, context.me.id);
    Buzz.thud(context);
    setState(() => _ticket = _Ticket.printing);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final slot = _slot.currentContext;
      if (slot == null || !slot.mounted) return;
      Scrollable.ensureVisible(
        slot,
        alignment: .18,
        duration: context.motion(const Duration(milliseconds: 620)),
        curve: Moves.inOut,
      );
    });
  }

  /// With motion off this is called while the page is still being built, so it
  /// waits for the frame to end.
  void _printed() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _ticket != _Ticket.printing) return;
    setState(() => _ticket = _Ticket.held);
    PetalBurst.fire(_slot.currentContext ?? context, RoleLook.of(context.me.role).flower);
  });

  void _tornUp() {
    if (!mounted) return;
    context.campus.board.toggleGoing(widget.id, context.me.id);
    setState(() => _ticket = _Ticket.none);
    say(
      context,
      'Your seat is free for someone else',
      icon: Icons.event_seat_rounded,
      paper: Paper.lilac,
    );
  }

  Future<void> _callOff(CampusEvent e) async {
    final n = e.going.where((id) => id != context.me.id).length + e.others;
    final sure = await confirm(
      context,
      title: 'Call it off?',
      line:
          'The poster comes down${switch (n) {
            0 => '',
            1 => ', and the one person with a ticket hears about it',
            _ => ', and $n people with a ticket hear about it',
          }}.',
      yes: 'Call it off',
      no: 'Leave it up',
    );
    if (!sure || !mounted) return;
    final board = context.campus.board;
    Navigator.of(context).pop();
    board.callOff(e.id);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<BoardStore>();
    final e = _event;
    if (e == null) {
      return const GonePage(
        title: 'What is on',
        line: 'This event is no longer planned.',
        action: 'See what is on',
        link: AppLink(LinkKind.event),
      );
    }
    final h = context.hues;
    final me = context.me;
    final now = context.watchNow();
    final people = context.campus.people;
    final faces = [for (final id in e.going) ?people.find(id)];
    final left = math.max(0, e.seats - e.count);
    final place = placeOf(e.place);
    final over = e.end.isBefore(now), today = sameDay(e.start, now) && !over;
    final inside = e.inside.contains(me.id);
    final own = !over && (me.id == e.byId || me.role == Role.admin);
    final width = math.min(300.0, MediaQuery.sizeOf(context).width * .7);
    return CampusPage(
      // The poster shows the name of the event in large letters, so the title
      // says how things stand instead.
      title: over
          ? 'This is over'
          : (inside
                ? 'You are in'
                : (e.start.isAfter(now) ? Fmt.day(e.start, now) : 'On right now')),
      controller: _scroll,
      footer: switch (_ticket) {
        _ when over || inside => null,
        _ when today && me.role == Role.security => CampusButton(
          'Check the tickets',
          icon: Icons.content_cut_rounded,
          onTap: () => context.push(DoorPage(e.id)),
        ),
        _Ticket.none => CampusButton(
          e.full ? 'Every seat is taken' : 'I am going',
          icon: e.full ? null : Icons.confirmation_number_rounded,
          onTap: e.full ? null : _go,
        ),
        _Ticket.printing => const CampusButton('Printing your ticket', onTap: null),
        _Ticket.held || _Ticket.tearing => CampusButton(
          'Give the ticket back',
          tone: Tone.quiet,
          onTap: _ticket == _Ticket.held ? () => setState(() => _ticket = _Ticket.tearing) : null,
        ),
      },
      children: [
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: width,
            child: PosterHero(id: e.id, child: Poster(e)),
          ),
        ),
        SizedBox(key: _slot, height: 26),
        Resize(
          child: switch (_ticket) {
            _Ticket.none => const SizedBox(width: double.infinity),
            _Ticket.printing => PrintOut(
              duration: const Duration(milliseconds: 1300),
              onDone: _printed,
              child: EventTicket(e, me),
            ),
            _Ticket.held || _Ticket.tearing => TornTicket(
              torn: _ticket == _Ticket.tearing,
              onTorn: _tornUp,
              child: EventTicket(e, me),
            ),
          },
        ),
        if (_ticket == _Ticket.held && today && !inside) ...[
          const SizedBox(height: 18),
          Handoff(
            to: Role.security,
            doing: 'to tear off your stub at the door',
            link: AppLink(LinkKind.event, e.id),
          ),
        ],
        if (_ticket != _Ticket.none) const SizedBox(height: 26),
        Text(e.about, style: T.body.size(17)),
        const SizedBox(height: 12),
        CampusRow(
          leading: SizedBox(
            width: 34,
            child: Icon(Icons.schedule_rounded, size: 25, color: h.bloomText),
          ),
          title: Fmt.dayTime(e.start, now),
          sub: 'For ${Fmt.span(Duration(minutes: (e.hours * 60).round()))}, hosted by ${e.host}',
        ),
        CampusRow(
          leading: SizedBox(
            width: 34,
            child: Icon(Icons.place_rounded, size: 25, color: h.bloomText),
          ),
          title: e.place,
          sub: place == null ? null : 'Show it on the map',
          trailing: place == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: place == null ? null : () => context.openLink(AppLink(LinkKind.map, place)),
          rule: false,
        ),
        const SectionHead('Who is going'),
        Row(
          children: [
            if (faces.isNotEmpty) ...[
              FaceStack(faces, size: 38, more: e.others, edge: h.ground),
              const SizedBox(width: 14),
            ],
            Expanded(child: Text(_company(faces, e, me), style: T.body)),
          ],
        ),
        const SizedBox(height: 18),
        MeterBar((e.count / e.seats).clamp(0, 1), label: '${e.count} of ${e.seats} seats taken'),
        const SizedBox(height: 9),
        if (left == 0)
          Text('No seats left. Someone may still give one back.', style: T.body.tint(h.inkSoft))
        else
          Row(
            children: [
              RollingNumber(left, style: T.figureSmall.size(17)),
              Expanded(child: Text(' of ${e.seats} seats left', style: T.body.tint(h.inkSoft))),
            ],
          ),
        if (own) ...[
          const SizedBox(height: 18),
          CampusButton('Call it off', tone: Tone.ghost, onTap: () => _callOff(e)),
        ],
      ],
    );
  }

  static String _company(List<Person> faces, CampusEvent e, Person me) {
    final mine = e.going.contains(me.id);
    final rest = e.count - (mine ? 1 : 0);
    if (rest == 0) return mine ? 'You are the first' : 'Nobody yet';
    return mine ? 'You and ${Fmt.plural(rest, 'other')}' : Fmt.plural(rest, 'person', 'people');
  }
}
