import 'dart:math' as math;

import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;

import '../../../core/core.dart';
import 'copy_route.dart';

/// The form for a new outpass. Sending it creates the pass in the
/// [OutpassStore], which asks the guardian for a signature, and opens the page
/// of the pass in place of the form.
class OutpassForm extends StatefulWidget {
  const OutpassForm({super.key, this.like});

  /// An earlier pass whose answers are filled in at the start. Without one the
  /// slip is empty.
  final Outpass? like;

  @override
  State<OutpassForm> createState() => _OutpassFormState();
}

class _OutpassFormState extends State<OutpassForm> {
  late PassKind? _kind = widget.like?.kind;
  late final _where = TextEditingController(text: widget.like?.destination);
  late final _why = TextEditingController(text: widget.like?.reason);

  /// The day and the times that the controls show before anything is chosen.
  late final _likely = _firstTimes(context.campus.clock.now);
  late DateTime _day = _likely.day;

  /// Times of leaving and of coming back, in minutes after midnight.
  late int _leave = _likely.leave;
  late int _back = _likely.back;

  /// Nights between the two.
  late int _nights = widget.like == null
      ? 0
      : daysBetween(widget.like!.leaveAt, widget.like!.backBy);

  /// Whether the times are written on the slip already. If the pass to copy lies
  /// ahead, as a declined one usually does, its times are taken over as well.
  late bool _leaveSet = widget.like?.leaveAt.isAfter(context.campus.clock.now) ?? false;
  late bool _backSet = _leaveSet;

  /// Suggestions for each kind of trip.
  static const _places = {
    PassKind.outing: ['Old Town', 'Civil Lines', 'Lakeside market', 'Railway station'],
    PassKind.home: <String>[],
    PassKind.urgent: ['Railway station'],
  };
  static const _reasons = {
    PassKind.outing: ['Dentist', 'Shopping', 'Family visit', 'Bank work'],
    PassKind.home: ['A family function', 'A festival'],
    PassKind.urgent: ['Someone is ill', 'I need a doctor', 'Family emergency'],
  };

  /// The times to start with. A copied trip keeps its times of day, and moves to
  /// the first day on which the time of leaving is still ahead.
  ({DateTime day, int leave, int back}) _firstTimes(DateTime now) {
    final like = widget.like;
    if (like == null) return _likelyTimes(now);
    int minutes(DateTime d) => d.hour * 60 + d.minute;
    final leave = minutes(like.leaveAt);
    final day = like.leaveAt.isAfter(now)
        ? like.leaveAt
        : DateTime(now.year, now.month, now.day + (leave > minutes(now) ? 0 : 1));
    return (day: dateOnly(day), leave: leave, back: minutes(like.backBy));
  }

  /// The times for a new trip: from the next quarter of an hour until seven in
  /// the evening, but two hours at least. After seven it is tomorrow from nine
  /// to seven.
  ///
  /// The gate lets people out up to [Outpass.grace] before the time, so a pass
  /// that is signed and stamped quickly can be used right away.
  static ({DateTime day, int leave, int back}) _likelyTimes(DateTime now) {
    final soon = ((now.hour * 60 + now.minute + 5) / 15).ceil() * 15;
    if (soon > 19 * 60) {
      return (day: DateTime(now.year, now.month, now.day + 1), leave: 9 * 60, back: 19 * 60);
    }
    final leave = math.max(soon, 6 * 60);
    return (day: dateOnly(now), leave: leave, back: math.max(leave + 120, 19 * 60));
  }

  @override
  void dispose() {
    _where.dispose();
    _why.dispose();
    super.dispose();
  }

  DateTime get _leaveAt => dayPlus(_day, 0, _leave);
  DateTime get _backBy => dayPlus(_day, _nights, _back);

  /// What is written in [c], or null when that is nothing.
  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  void _pick(PassKind k) => setState(() {
    _kind = k;
    _nights = k == PassKind.home ? 2 : 0;
  });

  /// Up to six answers to tap for this kind of trip. First come those that the
  /// student [wrote] on earlier slips of the same kind, or of the kind [like],
  /// and then those in [usual].
  List<String> _usual(
    Map<PassKind, List<String>> usual,
    String Function(Outpass) wrote, {
    PassKind? like,
  }) {
    final kind = _kind ?? PassKind.outing;
    final earlier = context.campus.outpass
        .of(context.me.id)
        .where((p) => p.kind == (like ?? kind))
        .map(wrote);
    return {...earlier, ...usual[kind]!}.take(6).toList();
  }

  /// The [usual] answers to tap, and below them a field for anything else, up to
  /// [most] characters long. Both write into [c].
  Widget _words(
    TextEditingController c,
    List<String> usual, {
    required String label,
    required String hint,
    required int most,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (usual.isNotEmpty) ...[
        ChoiceWrap(
          options: {for (final u in usual) u: u},
          isOn: (u) => c.text == u,
          onTap: (u) => setState(
            () => c.value = TextEditingValue(
              text: u,
              selection: TextSelection.collapsed(offset: u.length),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
      CampusField(
        label: label,
        controller: c,
        hint: hint,
        formatters: [LengthLimitingTextInputFormatter(most)],
        onChanged: (_) => setState(() {}),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final now = campus.clock.now;
    final me = context.me;
    final guardian = campus.people.find(me.guardianId) ?? campus.people.persona(Role.guardian);
    final open = campus.outpass.activeOf(me.id);
    final backwards = !_backBy.isAfter(_leaveAt);
    final curfew = _back > University.curfewHour * 60;
    return SlipForm(
      title: 'New outpass',
      paper: Paper.canary,
      form: 'Outpass',
      issuer: '${University.hostel}, room ${me.room}',
      to: guardian,
      toDoes: 'signs it first',
      send: 'Tear off and send',
      onSend: (context) {
        final pass = campus.outpass.request(
          studentId: me.id,
          kind: _kind!,
          reason: _why.text.trim(),
          destination: _where.text.trim(),
          leaveAt: _leaveAt,
          backBy: _backBy,
        );
        Navigator.of(context).pushReplacement(CopyRoute(pass, pad: CopyRoute.padOn(context)));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Three more people after you', style: T.title.size(23)),
          const SizedBox(height: 5),
          EvenText(
            '${guardian.first} signs, ${campus.people.persona(Role.warden).first} stamps, and ${campus.people.persona(Role.security).first} opens the gate.',
            style: T.body.tint(context.hues.inkSoft),
          ),
          const SizedBox(height: 18),
          Hands([
            Hand(me, 'Asks', now),
            Hand(guardian, 'Signs', null),
            Hand(campus.people.persona(Role.warden), 'Stamps', null),
            Hand(campus.people.persona(Role.security), 'Opens the gate', null),
          ]),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Kind of trip',
          question: 'What kind of trip is it?',
          hint: open == null ? null : 'One is still open, for ${Fmt.dayIn(open.leaveAt, now)}.',
          value: _kind?.label,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final k in PassKind.values) k: k.label},
            icons: const {
              PassKind.outing: Icons.directions_walk_rounded,
              PassKind.home: Icons.home_rounded,
              PassKind.urgent: Icons.priority_high_rounded,
            },
            isOn: (k) => k == _kind,
            onTap: _pick,
          ),
        ),
        SlipStep(
          label: 'Where to',
          question: 'Where are you going?',
          value: _text(_where),
          ask: (_) => _words(
            _where,
            _usual(
              _places,
              (p) => p.destination,
              like: _kind == PassKind.urgent ? PassKind.home : null,
            ),
            label: 'Or somewhere else',
            hint: _kind == PassKind.outing ? 'Market, clinic, a friend’s place' : 'Town or address',
            most: 60,
          ),
        ),
        SlipStep(
          label: 'Leaves',
          half: true,
          question: 'When do you leave?',
          value: _leaveSet ? Fmt.dayTime(_leaveAt, now) : null,
          onTurn: () => setState(() => _leaveSet = true),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DayStrip(
                first: dateOnly(now),
                value: _day,
                count: 10,
                onChanged: (d) => setState(() => (_day = d, _leaveSet = true)),
              ),
              const SizedBox(height: 14),
              TimeWheel(
                minutes: _leave,
                label: 'Leaving time',
                onChanged: (m) => setState(() => (_leave = m, _leaveSet = true)),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Back by',
          question: 'When are you back?',
          hint: backwards
              ? 'That is before you leave.'
              : curfew
              ? 'The hostel closes at ${University.curfewHour - 12} pm. The warden may ask why.'
              : 'The gate counts you as late after this.',
          value: _backSet && !backwards ? Fmt.dayTime(_backBy, now) : null,
          onTurn: () => setState(() {
            if (backwards) _back = math.min(_leave + 120, 24 * 60 - 15);
            _backSet = true;
          }),
          ask: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _nights == 0 ? 'Same day' : 'After ${Fmt.plural(_nights, 'night')}',
                      style: T.lead,
                    ),
                  ),
                  Counter(
                    value: _nights,
                    max: 10,
                    what: 'night',
                    onChanged: (n) => setState(() => (_nights = n, _backSet = true)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TimeWheel(
                minutes: _back,
                label: 'Time you are back',
                onChanged: (m) => setState(() => (_back = m, _backSet = true)),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Reason',
          question: 'What for?',
          value: _text(_why),
          ask: (_) => _words(
            _why,
            _usual(_reasons, (p) => p.reason),
            label: 'Or in your own words',
            hint: 'A few words are enough',
            most: 80,
          ),
        ),
      ],
    );
  }
}
