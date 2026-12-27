import '../../../../core/core.dart';

/// Stands under the attendance mark of a class. A student who was marked absent
/// or late can say here that this is wrong, and reads what the teacher decided.
/// Shows nothing when there is nothing to ask.
class MarkQuestion extends StatelessWidget {
  const MarkQuestion(this.c, {super.key});
  final ClassSession c;

  /// For how many days after the class a mark can be questioned.
  static const _days = 7;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow(), me = context.me;
    final marks = context.watch<AttendanceStore>();
    final mark = marks.markOf(me.id, c);
    if (mark == null || c.cancelled) return const SizedBox.shrink();
    final query = marks.registerFor(c).queries[me.id];
    final teacher = context.campus.people.byId(c.teacherId);
    final hurts = mark == Mark.absent || mark == Mark.late;
    if (query == null && (!hurts || daysBetween(c.start, now) > _days)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Swap(
        child: switch (query) {
          null => CampusButton(
            mark == Mark.late ? 'I was on time' : 'I was there',
            key: const ValueKey('ask'),
            icon: Icons.front_hand_rounded,
            tone: Tone.quiet,
            onTap: () => _ask(context, teacher, late: mark == Mark.late),
          ),
          MarkQuery(open: true, :final why) => Column(
            key: const ValueKey('asked'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('You said: “$why”', style: T.lead),
              const SizedBox(height: 3),
              Text(
                '${teacher.styled} looks at the register again. You hear about it here.',
                style: T.body.tint(h.inkSoft),
              ),
              if (teacher.id == Cast.teacher) ...[
                const SizedBox(height: 14),
                Handoff(
                  to: Role.teacher,
                  doing: 'to look again',
                  link: AppLink(LinkKind.register, c.id),
                ),
              ],
            ],
          ),
          MarkQuery(changed: true) => Row(
            key: const ValueKey('changed'),
            children: [
              Icon(Icons.check_circle_rounded, size: 21, color: h.good),
              const SizedBox(width: 9),
              Expanded(
                child: Text('${teacher.styled} looked again and changed it.', style: T.lead),
              ),
            ],
          ),
          MarkQuery(:final answer) => Column(
            key: const ValueKey('stays'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('It stays as it is.', style: T.lead),
              const SizedBox(height: 3),
              Text('${teacher.styled} says: “$answer”', style: T.body.tint(h.inkSoft)),
            ],
          ),
        },
      ),
    );
  }

  Future<void> _ask(BuildContext context, Person teacher, {required bool late}) async {
    final marks = context.campus.attendance, me = context.me;
    final why = await showCampusSheet<String>(
      context,
      title: 'Tell ${teacher.styled}',
      lead: 'They look at the register again. You can ask once for each class.',
      builder: (_) => _Why(late: late),
    );
    if (why != null) marks.question(c, me.id, why);
  }
}

class _Why extends StatefulWidget {
  const _Why({required this.late});
  final bool late;

  @override
  State<_Why> createState() => _WhyState();
}

class _WhyState extends State<_Why> {
  final _own = TextEditingController();

  late final _usual = widget.late
      ? const ['I was there before the first name', 'The class before ran over']
      : const [
          'I sat at the back',
          'I came in after my name was called',
          'I handed work in that day',
        ];

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ChoiceWrap(
        options: {for (final w in _usual) w: w},
        isOn: (w) => w == _own.text,
        onTap: (w) => setState(() => _own.text = w),
      ),
      const SizedBox(height: 16),
      CampusField(
        label: 'In your own words',
        controller: _own,
        hint: 'Where you were, or who saw you',
        maxLength: 90,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      CampusButton(
        'Send it',
        icon: Icons.send_rounded,
        onTap: _own.text.trim().isEmpty ? null : () => Navigator.pop(context, _own.text.trim()),
      ),
    ],
  );
}
