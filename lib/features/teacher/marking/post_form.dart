import '../../../core/core.dart';
import '../people/sections.dart';
import 'work_page.dart';

/// Sets new work: a white sheet, filled in once and handed to a whole class.
class PostWorkForm extends StatefulWidget {
  const PostWorkForm({super.key});

  @override
  State<PostWorkForm> createState() => _PostWorkFormState();
}

class _PostWorkFormState extends State<PostWorkForm> {
  final _title = TextEditingController();
  final _brief = TextEditingController();
  String? _section;
  DateTime? _day;

  /// When it is due on that day, in minutes after midnight.
  int _time = 23 * 60 + 45;
  int? _points;

  static const _briefs = ['Work alone', 'Pairs are fine', 'Show every step', 'One page at most'];

  @override
  void dispose() {
    _title.dispose();
    _brief.dispose();
    super.dispose();
  }

  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  DateTime get _due => dayPlus(_day!, 0, _time);

  void _add(String line) => setState(() {
    final now = _brief.text.trim();
    final text = now.contains('$line.')
        ? now.replaceAll('$line.', '').replaceAll('  ', ' ').trim()
        : '$now $line.'.trim();
    _brief.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });

  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    final now = c.clock.now;
    final me = context.me;
    final taught = taughtBy(c.timetable, me.id);
    final count = _section == null ? 0 : c.people.section(_section!).length;
    final past = _day != null && !_due.isAfter(now);
    return SlipForm(
      title: 'New work',
      paper: Paper.white,
      form: 'Assignment',
      issuer: '${me.styled}, Computer Science',
      send: 'Hand it out',
      onSend: (context) {
        final a = c.work.post(
          code: taught[_section]!.code,
          section: _section!,
          title: _title.text.trim(),
          brief: _brief.text.trim(),
          due: _due,
          points: _points!,
        );
        context.goOn(AppLink(LinkKind.work, a.id), WorkPage(a.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count copies', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            'Everyone in $_section gets this now. What they hand in lands on your marking pile.',
            style: T.body.tint(context.hues.inkSoft),
          ),
          const SizedBox(height: 16),
          FaceStack(c.people.section(_section!), size: 38, max: 6, edge: context.hues.ground),
        ],
      ),
      steps: [
        SlipStep(
          label: 'For',
          question: 'Which class is it for?',
          value: _section == null ? null : '$_section, ${taught[_section]!.name}',
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {for (final e in taught.entries) e.key: '${e.key}, ${e.value.name}'},
            isOn: (s) => s == _section,
            onTap: (s) => setState(() => _section = s),
          ),
        ),
        SlipStep(
          label: 'Title',
          question: 'What is it called?',
          value: _text(_title),
          ask: (_) => CampusField(
            label: 'Title',
            controller: _title,
            hint: 'Queue simulator',
            maxLength: 48,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'What to do',
          question: 'What should they do?',
          value: _text(_brief),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CampusField(
                label: 'Task',
                controller: _brief,
                hint: 'Two or three sentences',
                lines: 3,
                maxLength: 220,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              ChoiceWrap(
                options: {for (final b in _briefs) b: b},
                isOn: (b) => _brief.text.contains('$b.'),
                onTap: _add,
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Due',
          half: true,
          question: 'When is it due?',
          hint: past ? 'That time has passed.' : null,
          value: _day == null || past ? null : Fmt.dayTime(_due, now),
          // Three days ahead is as far as the strip shows without sliding it.
          onTurn: () => setState(() => _day ??= dayPlus(now, 3)),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DayStrip(
                first: dateOnly(now),
                value: _day,
                count: 21,
                onChanged: (d) => setState(() => _day = d),
              ),
              const SizedBox(height: 14),
              TimeWheel(
                minutes: _time,
                label: 'Time it is due',
                onChanged: (m) => setState(() => (_time = m, _day ??= dateOnly(now))),
              ),
            ],
          ),
        ),
        SlipStep(
          label: 'Marks',
          question: 'How many marks is it worth?',
          value: _points == null ? null : '$_points',
          auto: true,
          ask: (_) => ChoiceWrap(
            options: {
              for (final p in const [5, 10, 15, 20, 25, 30, 50]) p: '$p',
            },
            isOn: (p) => p == _points,
            onTap: (p) => setState(() => _points = p),
          ),
        ),
      ],
    );
  }
}
