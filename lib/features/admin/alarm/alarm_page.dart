import '../../../core/core.dart';
import 'belfry.dart';

/// Rings the bell for the whole campus: one message covers every screen until
/// the registrar ends the alarm. The button has to be held, because an alarm
/// cannot be taken back quietly.
class AlarmPage extends StatefulWidget {
  const AlarmPage({super.key});

  @override
  State<AlarmPage> createState() => _AlarmPageState();
}

class _AlarmPageState extends State<AlarmPage> {
  final _own = TextEditingController();
  int _pick = 0;

  static final _usual = {
    'Leave the building':
        'Leave your building by the nearest stairs. Meet at ${University.place('ground').name}.',
    'Stay inside': 'Stay where you are. Lock the door and keep away from the windows.',
    'Stay off the roads':
        'The roads on campus are not safe. Stay in your building until you hear from us.',
    'This is a drill':
        'This is a drill. Walk to ${University.place('ground').name} and say that you are safe.',
  };

  String get _message =>
      _own.text.trim().isEmpty ? _usual.values.elementAt(_pick) : _own.text.trim();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _ring() {
    FocusManager.instance.primaryFocus?.unfocus();
    context.campus.safety.broadcast(_message, context.me.id);
  }

  void _standDown() {
    context.campus.safety.standDown();
    say(context, 'It is over. Every screen is back', icon: Icons.notifications_off_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyStore>();
    final now = context.watchNow();
    final e = safety.emergency;
    final all = context.watch<PeopleStore>().all.length;
    const ink = Color(0xFFFFF4E2);
    return ScenePage(
      title: 'Alarm',
      ink: ink,
      edge: SceneEdge.flat,
      height: 400,
      share: .46,
      headline: e == null
          ? const SceneTitle(
              'Ring the alarm',
              above: 'For everyone on campus',
              below: 'One message over every screen.',
              ink: ink,
            )
          : SceneTitle(
              'The alarm is on',
              above: 'Since ${Fmt.time(e.at)}',
              below: '${e.safe.length} of $all people are safe.',
              ink: ink,
            ),
      scene: (context, clear) =>
          Belfry(clear: clear, hour: now.hour + now.minute / 60, swing: e == null ? 0 : 1),
      footer: e == null
          ? HoldButton(
              label: 'Hold to ring the alarm',
              holding: 'Keep holding',
              icon: Icons.notifications_active_rounded,
              color: context.hues.bad,
              ink: Hues.on(context.hues.bad),
              onDone: _ring,
            )
          : SlideToAct(
              label: 'Slide to stand down',
              icon: Icons.notifications_off_rounded,
              onDone: _standDown,
            ),
      children: e == null ? _compose(context) : _live(context, e, all),
    );
  }

  List<Widget> _compose(BuildContext context) {
    final h = context.hues;
    return [
      const SectionHead('What should people do?'),
      ChoiceWrap<int>(
        options: {for (final (i, k) in _usual.keys.indexed) i: k},
        isOn: (i) => i == _pick && _own.text.trim().isEmpty,
        onTap: (i) => setState(() {
          _pick = i;
          _own.clear();
        }),
      ),
      const SizedBox(height: 16),
      CampusField(
        label: 'Or in your own words',
        controller: _own,
        hint: 'What to do, and where to go',
        lines: 2,
        maxLength: 160,
        onChanged: (_) => setState(() {}),
      ),
      const SectionHead('This is what they read'),
      Resize(
        child: DecoratedBox(
          decoration: ShapeDecoration(color: const Color(0xFFB3190F), shape: Corners.soft()),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.notifications_active_rounded, color: Color(0xFFFFFFFF)),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(_message, style: T.lead.size(18).tint(const Color(0xFFFFFFFF))),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        'It covers what they are doing until they say that they are safe. You see the count, and only you can end it.',
        style: T.body.tint(h.inkSoft),
      ),
    ];
  }

  List<Widget> _live(BuildContext context, Emergency e, int all) {
    final h = context.hues, people = context.campus.people;
    final missing = [
      for (final p in people.staff)
        if (!e.safe.contains(p.id) && p.id != e.byId) p,
    ];
    final students = people.students.where((p) => !e.safe.contains(p.id)).length;
    return [
      const SizedBox(height: 22),
      Text(e.message, style: T.title.size(22)),
      const SizedBox(height: 16),
      MeterBar(
        e.safe.length / all,
        color: h.good,
        thick: 14,
        label: '${e.safe.length} of $all people are safe',
      ),
      const SizedBox(height: 8),
      Text(
        students == 0
            ? 'Every student has answered.'
            : '${Fmt.plural(students, 'student')} did not answer yet.',
        style: T.body.tint(h.inkSoft),
      ),
      if (missing.isNotEmpty) SectionHead('Staff without an answer, ${missing.length}'),
      for (final (i, p) in missing.take(8).indexed)
        CampusRow(
          key: ValueKey(p.id),
          leading: FaceAvatar.of(p),
          title: p.styled,
          sub: p.title,
          rule: i < missing.length - 1 && i < 7,
          onTap: () => context.showPerson(p),
          trailing: RoundButton(
            Icons.call_rounded,
            label: 'Call ${p.first}',
            onTap: () => context.call(p),
          ),
        ),
    ];
  }
}
