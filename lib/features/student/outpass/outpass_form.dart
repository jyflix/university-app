import 'dart:math' as math;

import '../../../core/core.dart';
import 'outpass_page.dart';

/// Fills in the canary slip and sends it to the guardian.
class OutpassForm extends StatefulWidget {
  const OutpassForm({super.key, this.like});

  /// An earlier pass to copy from.
  final Outpass? like;

  @override
  State<OutpassForm> createState() => _OutpassFormState();
}

class _OutpassFormState extends State<OutpassForm> {
  late PassKind? _kind = widget.like?.kind;
  late final _where = TextEditingController(text: widget.like?.destination);
  late final _why = TextEditingController(text: widget.like?.reason);
  late final _likely = _likelyTimes(context.campus.clock.now);
  late DateTime _day = _likely.day;
  bool _leaveSet = false;
  bool _backSet = false;
  late int _leave = _likely.leave;
  late int _back = _likely.back;
  int _nights = 0;

  static const _outings = ['Old Town', 'Civil Lines', 'Lakeside market', 'Railway station'];
  static const _reasons = ['Dentist', 'Shopping', 'Family visit', 'Bank work'];

  /// The next quarter of an hour, and two hours or more to be out. Late in the
  /// evening that is tomorrow. The gate lets people out a little before the
  /// time, so a pass that is signed and stamped quickly works right away.
  static ({DateTime day, int leave, int back}) _likelyTimes(DateTime now) {
    final soon = ((now.hour * 60 + now.minute + 5) / 15).ceil() * 15;
    if (soon > 19 * 60) return (day: DateTime(now.year, now.month, now.day + 1), leave: 9 * 60, back: 19 * 60);
    final leave = math.max(soon, 6 * 60);
    return (day: dateOnly(now), leave: leave, back: math.max(leave + 120, 19 * 60));
  }

  @override
  void dispose() {
    _where.dispose();
    _why.dispose();
    super.dispose();
  }

  DateTime get _leaveAt => _day.add(Duration(minutes: _leave));
  DateTime get _backBy => _day.add(Duration(days: _nights, minutes: _back));
  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  void _pick(PassKind k) => setState(() {
        _kind = k;
        _nights = k == PassKind.home ? 2 : 0;
      });

  void _suggest(TextEditingController c, String text) => setState(() {
        c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      });

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final now = campus.clock.now;
    final me = context.me;
    final guardian = campus.people.find(me.guardianId) ?? campus.people.persona(Role.guardian);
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
        final pass = campus.outpass.request(studentId: me.id, kind: _kind!, reason: _why.text.trim(), destination: _where.text.trim(), leaveAt: _leaveAt, backBy: _backBy);
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => OutpassPage(pass.id)));
      },
      ready: (context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Three more people after you', style: T.title.size(23)),
        const SizedBox(height: 5),
        Text('${guardian.first} signs, ${campus.people.persona(Role.warden).first} stamps, and ${campus.people.persona(Role.security).first} opens the gate.', style: T.body.tint(context.hues.inkSoft)),
        const SizedBox(height: 18),
        Hands([
          Hand(me, 'Asks', now),
          Hand(guardian, 'Signs', null),
          Hand(campus.people.persona(Role.warden), 'Stamps', null),
          Hand(campus.people.persona(Role.security), 'Opens the gate', null),
        ]),
      ]),
      steps: [
        SlipStep(
          label: 'Kind of trip',
          question: 'What kind of trip is it?',
          value: _kind?.label,
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final k in PassKind.values) k: k.label},
            icons: const {PassKind.outing: Icons.directions_walk_rounded, PassKind.home: Icons.home_rounded, PassKind.urgent: Icons.priority_high_rounded},
            isOn: (k) => k == _kind,
            onTap: _pick,
          ),
        ),
        SlipStep(
          label: 'Where to',
          question: 'Where are you going?',
          value: _text(_where),
          ask: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CampusField(label: 'Place', controller: _where, hint: _kind == PassKind.home ? 'Town or address' : 'Market, clinic, a friend’s place', maxLength: 60, onChanged: (_) => setState(() {})),
            const SizedBox(height: 10),
            ChoiceWrap(options: {for (final o in _outings) o: o}, isOn: (o) => _where.text == o, onTap: (o) => _suggest(_where, o)),
          ]),
        ),
        SlipStep(
          label: 'Leaves',
          half: true,
          question: 'When do you leave?',
          value: _leaveSet ? Fmt.dayTime(_leaveAt, now) : null,
          onTurn: () => setState(() => _leaveSet = true),
          ask: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DayStrip(first: dateOnly(now), value: _day, count: 10, onChanged: (d) => setState(() => (_day = d, _leaveSet = true))),
            const SizedBox(height: 14),
            TimeWheel(minutes: _leave, label: 'Leaving time', onChanged: (m) => setState(() => (_leave = m, _leaveSet = true))),
          ]),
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
          ask: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(_nights == 0 ? 'Same day' : 'After ${Fmt.plural(_nights, 'night')}', style: T.lead)),
              Counter(value: _nights, max: 10, what: 'night', onChanged: (n) => setState(() => (_nights = n, _backSet = true))),
            ]),
            const SizedBox(height: 14),
            TimeWheel(minutes: _back, label: 'Time you are back', onChanged: (m) => setState(() => (_back = m, _backSet = true))),
          ]),
        ),
        SlipStep(
          label: 'Reason',
          question: 'What for?',
          value: _text(_why),
          ask: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CampusField(label: 'Reason', controller: _why, hint: 'A few words are enough', maxLength: 80, onChanged: (_) => setState(() {})),
            const SizedBox(height: 10),
            ChoiceWrap(options: {for (final r in _reasons) r: r}, isOn: (r) => _why.text == r, onTap: (r) => _suggest(_why, r)),
          ]),
        ),
      ],
    );
  }
}
