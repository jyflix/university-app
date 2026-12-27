import '../../../../core/core.dart';
import '../others/item_page.dart';
import 'gate_scene.dart';
import 'guests.dart';
import 'paper_plane.dart';
import 'visitor_form.dart';

/// Everyone who comes to see me, on their way to Banyan Gate. With [id], one
/// guest and their pass, which can be thrown over to them.
class VisitorPage extends StatefulWidget {
  const VisitorPage({super.key, this.id});
  final String? id;

  @override
  State<VisitorPage> createState() => _VisitorPageState();
}

class _VisitorPageState extends State<VisitorPage> {
  final _plane = GlobalKey<PaperPlaneState>();

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final me = context.me;
    final one = widget.id == null
        ? null
        : gate.visitors.where((v) => v.id == widget.id).firstOrNull;
    if (widget.id != null && one == null) return const DeadEnd(LinkKind.visitor);
    final mine = gate.visitorsOf(me.wardId ?? me.id)
      ..sort((a, b) => a.expectedAt.compareTo(b.expectedAt));
    final here = one != null
        ? [one]
        : [
            for (final v in mine)
              if (v.status == VisitorStatus.inside ||
                  v.status == VisitorStatus.expected && sameDay(v.expectedAt, now))
                v,
          ];
    final sky = SkyTone.at(now.hour + now.minute / 60, dim: context.hues.dark ? .22 : 0);
    final canSend =
        one != null &&
        one.status == VisitorStatus.expected &&
        !one.sent &&
        !one.asked &&
        !one.isOf(me);
    final asks =
        one != null &&
        one.status == VisitorStatus.expected &&
        one.asked &&
        one.welcome == null &&
        one.hostId == me.id;
    final (line, below) = one == null ? _all(here, mine, now) : _about(one, me, now);
    return ScenePage(
      title: one?.name ?? 'Visitors',
      ink: sky.barInk,
      height: 440,
      picture: 216,
      headline: SceneTitle(line, above: University.mainGate, below: below, ink: sky.ink),
      scene: (context, clear) => GateScene(
        clear: clear,
        guests: here,
        planeKey: _plane,
        onSend: canSend ? () => _landed(one) : null,
      ),
      footer: asks
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CampusButton(
                  'Let them in',
                  icon: Icons.door_front_door_rounded,
                  onTap: () => _answer(one, true),
                ),
                const SizedBox(height: 6),
                CampusButton('Turn them away', tone: Tone.ghost, onTap: () => _answer(one, false)),
              ],
            )
          : one == null
          ? Builder(
              builder: (button) => CampusButton(
                me.wardId == null
                    ? 'Expect a visitor'
                    : 'I am coming to see ${context.campus.people.byId(me.wardId!).first}',
                icon: Icons.person_add_rounded,
                onTap: () => button.pushPaper(const VisitorForm(), paper: Paper.lilac),
              ),
            )
          : (canSend
                ? CampusButton(
                    'Send the pass',
                    icon: Icons.send_rounded,
                    onTap: () => _plane.currentState?.fly(),
                  )
                : null),
      children: one == null ? _list(context, mine, now) : _pass(context, one, now),
    );
  }

  void _landed(Visitor v) {
    context.campus.gate.markSent(v.id);
    say(context, '${v.short} has the pass', icon: Icons.send_rounded, paper: Paper.lilac);
  }

  void _callOff(Visitor v, bool self) {
    Buzz.tap(context);
    say(
      context,
      self
          ? 'The gate does not expect you any more'
          : 'The gate does not expect ${v.short} any more',
      icon: Icons.undo_rounded,
      paper: Paper.lilac,
    );
    Navigator.of(context).pop();
    context.campus.gate.withdraw(v.id, by: context.me.id);
  }

  void _answer(Visitor v, bool welcome) {
    Buzz.thud(context);
    context.campus.gate.answer(v.id, welcome: welcome);
  }

  (String, String) _all(List<Visitor> here, List<Visitor> mine, DateTime now) {
    final inside = here.where((v) => v.status == VisitorStatus.inside).toList();
    if (inside.isNotEmpty) {
      return (
        inside.length == 1
            ? '${inside.first.short} is inside'
            : '${inside.length} guests are inside',
        'Since ${Fmt.time(inside.first.inAt ?? now)}.',
      );
    }
    if (here.isNotEmpty) {
      return (
        '${here.first.short} is coming',
        '${here.first.purpose}, at ${Fmt.time(here.first.expectedAt)}.',
      );
    }
    final later = mine.where((v) => v.status == VisitorStatus.expected).firstOrNull;
    return (
      'Nobody today',
      later == null
          ? 'Tell the gate, and nobody has to call you.'
          : '${later.short} comes ${Fmt.dayIn(later.expectedAt, now)}.',
    );
  }

  (String, String) _about(Visitor v, Person me, DateTime now) {
    final self = v.isOf(me);
    final guard = context.campus.people.persona(Role.security).first;
    return switch (v.status) {
      VisitorStatus.expected when v.asked => (
        '${v.short} is at the gate',
        switch (v.welcome) {
          null => '$guard asks if you expect them.',
          true => 'You said yes. $guard lets them in.',
          false => 'You said no. $guard turns them away.',
        },
      ),
      VisitorStatus.expected when v.expectedAt.isBefore(now) => (
        self ? 'You are expected' : '${v.short} is due',
        'Since ${sameDay(v.expectedAt, now) ? Fmt.time(v.expectedAt) : Fmt.dayTimeIn(v.expectedAt, now)}.',
      ),
      VisitorStatus.expected => (
        self ? 'You are expected' : '${v.short} is coming',
        '${Fmt.dayTime(v.expectedAt, now)}.${v.sent || self ? '' : ' Throw the pass.'}',
      ),
      VisitorStatus.inside => (
        self ? 'You are inside' : '${v.short} is inside',
        v.inAt == null || now.difference(v.inAt!).inMinutes < 1
            ? 'Just came in at the gate.'
            : 'Since ${Fmt.time(v.inAt!)}, ${Fmt.span(now.difference(v.inAt!))}.',
      ),
      VisitorStatus.left => (
        self ? 'You went home' : '${v.short} went home',
        v.outAt == null ? 'Left at the gate.' : 'Left ${Fmt.dayTimeIn(v.outAt!, now)}.',
      ),
      VisitorStatus.turnedAway => (
        'Turned away',
        'The gate did not let ${self ? 'you' : v.short} in.',
      ),
    };
  }

  List<Widget> _list(BuildContext context, List<Visitor> mine, DateTime now) {
    final guard = context.campus.people.persona(Role.security).first;
    if (mine.isEmpty) {
      return [
        const SizedBox(height: 20),
        Text(
          context.me.wardId == null
              ? 'No visitors so far. Write a pass, throw it over to your guest, and $guard lets them in.'
              : 'Say when you come. $guard has your name at the gate, and nobody has to call.',
          style: T.body.size(16.5).tint(context.hues.inkSoft),
        ),
      ];
    }
    List<(String, Widget)> those(bool Function(Visitor) test) => [
      for (final v in mine)
        if (test(v)) (v.id, VisitorSlip(v, compact: true, lift: .5)),
    ];
    final inside = those((v) => v.status == VisitorStatus.inside),
        coming = those((v) => v.status == VisitorStatus.expected);
    return [
      SlipList(LinkKind.visitor, inside, title: 'Inside', top: 20),
      SlipList(LinkKind.visitor, coming, title: 'Expected', top: inside.isEmpty ? 20 : Gap.section),
      SlipList(
        LinkKind.visitor,
        those((v) => v.status == VisitorStatus.left || v.status == VisitorStatus.turnedAway)
            .reversed
            .toList(),
        title: 'Earlier',
        top: inside.isEmpty && coming.isEmpty ? 20 : Gap.section,
      ),
    ];
  }

  List<Widget> _pass(BuildContext context, Visitor v, DateTime now) {
    final self = v.isOf(context.me);
    final people = context.campus.people;
    final guard = people.persona(Role.security);
    final came = v.status == VisitorStatus.inside || v.status == VisitorStatus.left;
    final away = v.status == VisitorStatus.turnedAway;
    return [
      const SizedBox(height: 18),
      SlipHero(id: '${LinkKind.visitor}-${v.id}', child: VisitorSlip(v)),
      if (v.status == VisitorStatus.expected && !v.asked) ...[
        const SizedBox(height: 14),
        Text(
          self
              ? 'Show the code ${v.code} at the gate.'
              : '${v.short} shows the code ${v.code} at the gate. Nothing is really sent.',
          style: T.body.tint(context.hues.inkSoft),
        ),
      ],
      const SizedBox(height: 26),
      Trail([
        if (v.asked)
          TrailStep(
            '${guard.first} asks you',
            sub: switch (v.welcome) {
              true => 'You said yes',
              false => 'You said no',
              null =>
                v.status == VisitorStatus.expected ? 'Not answered yet' : 'Answered on the phone',
            },
            done: v.welcome != null || v.status != VisitorStatus.expected,
            who: guard,
          )
        else if (!self)
          TrailStep(
            'Pass sent',
            sub: v.sent || v.status != VisitorStatus.expected
                ? 'With the code ${v.code}'
                : 'Not yet',
            done: v.sent || v.status != VisitorStatus.expected,
            who: people.find(v.hostId),
          ),
        if (v.status == VisitorStatus.expected && v.welcome == false)
          TrailStep('Is turned away', sub: '${guard.first} tells them', done: false, who: guard)
        else
          away
              ? TrailStep(
                  'Turned away',
                  sub:
                      '${v.outAt == null ? '' : '${Fmt.dayTime(v.outAt!, now)}. '}${v.welcome == false ? 'You did not expect them.' : 'Ask ${guard.first} what was missing.'}',
                  done: true,
                  stopped: true,
                  who: guard,
                )
              : TrailStep(
                  came ? 'Came in' : 'Comes in',
                  sub: v.inAt != null
                      ? Fmt.dayTime(v.inAt!, now)
                      : (v.asked
                            ? '${guard.first} opens the bar'
                            : '${guard.first} checks the code'),
                  done: came,
                  who: guard,
                ),
        if (!away && v.welcome != false)
          TrailStep(
            v.status == VisitorStatus.left ? 'Went home' : 'Goes home',
            sub: v.outAt != null ? Fmt.dayTime(v.outAt!, now) : 'The gate notes the time',
            done: v.status == VisitorStatus.left,
            who: guard,
          ),
      ]),
      if (v.status == VisitorStatus.inside ||
          v.status == VisitorStatus.expected && (!v.asked || v.welcome != null)) ...[
        const SizedBox(height: 24),
        Handoff(
          to: Role.security,
          doing: v.status == VisitorStatus.inside
              ? 'to see them out'
              : (v.welcome == false ? 'to turn them away' : 'to let them in'),
          link: AppLink(LinkKind.visitor, v.id),
        ),
      ],
      if (!self && !came) ...[const SizedBox(height: 18), Fact('Phone', v.phone)],
      if (v.status == VisitorStatus.expected && !v.asked) ...[
        const SizedBox(height: 18),
        CampusButton(
          self ? 'I am not coming' : 'Take the pass back',
          tone: Tone.ghost,
          onTap: () => _callOff(v, self),
        ),
      ],
    ];
  }
}
