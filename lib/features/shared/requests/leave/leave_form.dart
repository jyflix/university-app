import '../../../../core/core.dart';
import 'branch.dart';
import 'classes_hit.dart';
import 'leave_page.dart';
import 'range_calendar.dart';

/// Asks the registrar for days off. Every day picked takes a leaf off the
/// branch.
class LeaveForm extends StatefulWidget {
  const LeaveForm({super.key});

  @override
  State<LeaveForm> createState() => _LeaveFormState();
}

class _LeaveFormState extends State<LeaveForm> {
  DayRange? _range;
  final _why = TextEditingController();
  String? _coverId;
  bool _nobody = false;

  static const _reasons = ['Family function', 'Conference', 'Not feeling well', 'Moving house'];

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final me = context.me;
    final now = campus.clock.now;
    final today = dateOnly(now);
    final registrar = campus.people.persona(Role.admin);
    // Days that still wait for an answer cannot be asked for twice.
    final waiting = campus.leave
        .of(me.id)
        .where((l) => l.status == LeaveStatus.pending)
        .fold(0, (s, l) => s + l.days);
    final balance = campus.leave.balance(me.id) - waiting;
    final range = _range;
    final days = range?.days ?? 0;
    final over = days > balance;
    final classes = range == null
        ? const <ClassSession>[]
        : campus.leave.classesBetween(me.id, range.from, range.to);
    // On a short screen the branch is lower, so that the question stays in sight.
    final short = MediaQuery.sizeOf(context).height < 700;
    final colleagues = [
      for (final p in campus.people.ofRole(me.role))
        if (p.id != me.id) p,
    ];
    return SlipForm(
      title: 'Ask for leave',
      paper: Paper.buff,
      form: 'Leave request',
      issuer: 'Office of the Registrar',
      to: registrar,
      toDoes: 'decides',
      send: 'Tear off and send',
      onSend: (context) {
        final leave = campus.leave.ask(
          personId: me.id,
          from: range!.from,
          to: range.to,
          reason: _why.text.trim(),
          coverId: _coverId,
        );
        context.goOn(AppLink(LinkKind.leave, leave.id), LeavePage(id: leave.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            classes.isEmpty
                ? 'Ready to go'
                : '${Fmt.plural(classes.length, 'class', 'classes')} on those days',
            style: T.title.size(23),
          ),
          const SizedBox(height: 5),
          if (classes.isEmpty)
            Text(
              '${registrar.styled} puts a seal on it, or says why not.',
              style: T.body.tint(context.hues.inkSoft),
            )
          else
            ClassesHit(classes, cover: campus.people.find(_coverId)),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Days off',
          question: 'Which days?',
          // Always one line. With two, the calendar would move under the finger.
          hint: over
              ? '${Fmt.plural(days, 'day')}, but you have ${balance > 0 ? balance : 'none'}.'
              : days == 0
              ? 'Drag across them.'
              : '${Fmt.plural(days, 'day')}. ${Fmt.plural(balance - days, 'day')} left after that.',
          value: range == null || over
              ? null
              : (days == 1
                    ? Fmt.date(range.from)
                    : '${Fmt.date(range.from)} to ${Fmt.date(range.to)}'),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: short ? 86 : 124,
                child: LeaveBranch(
                  left: (balance - days).clamp(0, LeaveBranch.days),
                  asked: waiting + days,
                  top: short ? 8 : 16,
                  leaf: short ? 23 : 31,
                ),
              ),
              SizedBox(height: short ? 8 : 12),
              RangeCalendar(
                today: today,
                value: range,
                marks: {
                  for (var i = 0; i < 35; i++)
                    if (dayPlus(today, i) case final d
                        when campus.leave.classesBetween(me.id, d, d).isNotEmpty)
                      d,
                },
                onChanged: (r) => setState(() => _range = r),
              ),
              const SizedBox(height: 8),
              Text(
                'Sundays count too.${me.role == Role.teacher ? ' A dot is a day with classes.' : ''}',
                style: T.small.tint(context.hues.inkSoft),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Reason',
          question: 'What for?',
          value: _why.text.trim().isEmpty ? null : _why.text.trim(),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampusField(
                label: 'Reason',
                controller: _why,
                hint: 'One line is enough',
                maxLength: 80,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              ChoiceWrap(
                options: {for (final r in _reasons) r: r},
                isOn: (r) => _why.text == r,
                onTap: (r) => setState(() => _why.text = r),
              ),
            ],
          ),
        ),
        if (colleagues.isNotEmpty)
          SlipStep(
            label: me.role == Role.teacher ? 'Classes taken by' : 'Work taken by',
            question: 'Who stands in for you?',
            hint: classes.isEmpty ? null : 'Those who teach at the same time are marked.',
            value: _nobody ? 'Nobody' : campus.people.find(_coverId)?.styled,
            auto: true,
            ask: (_) => Column(
              children: [
                for (final p in colleagues)
                  _Colleague(
                    p,
                    free: classes.where((s) => campus.leave.free(p.id, s)).length,
                    of: classes.length,
                    on: p.id == _coverId,
                    onTap: () => setState(() => (_coverId = p.id, _nobody = false)),
                  ),
                CampusRow(
                  leading: const GlyphDisc(Icons.person_off_rounded),
                  title: 'Nobody',
                  sub: me.role == Role.teacher
                      ? 'The classes are cancelled'
                      : 'It waits until you are back',
                  trailing: _nobody
                      ? Icon(Icons.check_rounded, color: context.hues.bloomText)
                      : null,
                  rule: false,
                  onTap: () => setState(() => (_coverId = null, _nobody = true)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Colleague extends StatelessWidget {
  const _Colleague(
    this.person, {
    required this.free,
    required this.of,
    required this.on,
    required this.onTap,
  });
  final Person person;

  /// How many of the classes they could take, and how many there are.
  final int free;
  final int of;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CampusRow(
    leading: FaceAvatar.of(person),
    title: person.styled,
    sub: person.title,
    trailing: on
        ? Icon(Icons.check_rounded, color: context.hues.bloomText)
        : (free == of
              ? null
              : Pill(free == 0 ? 'Not free' : 'Free for $free of $of', tone: PillTone.warn)),
    onTap: onTap,
  );
}
