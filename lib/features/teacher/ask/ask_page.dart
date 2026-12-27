import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall_palette.dart';
import '../people/sections.dart';
import 'poll_page.dart';

/// Puts a question to a whole section. Three are ready and go out with one
/// tap. Your own is written on the board as you type it.
class AskPage extends StatefulWidget {
  const AskPage({super.key, this.section});

  /// The section to ask. Null means the one whose class is on or comes next.
  final String? section;

  @override
  State<AskPage> createState() => _AskPageState();
}

class _AskPageState extends State<AskPage> {
  late String _section =
      widget.section ??
      context.campus.timetable
          .teacherNowOrNext(context.me.id, context.campus.clock.now)
          ?.slot
          .section ??
      'CS-2A';
  final _question = TextEditingController();
  final _options = [TextEditingController(), TextEditingController()];

  static const _ready = [
    ('Did that make sense?', ['Yes', 'Almost', 'Not yet']),
    ('How is the pace?', ['Too slow', 'About right', 'Too fast']),
    ('Shall we do one more example?', ['Yes', 'No, go on']),
  ];

  @override
  void dispose() {
    _question.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  List<String> get _written => [
    for (final o in _options)
      if (o.text.trim().isNotEmpty) o.text.trim(),
  ];
  bool get _complete =>
      _question.text.trim().isNotEmpty &&
      _written.length >= 2 &&
      _written.toSet().length == _written.length;

  void _ask(String question, List<String> options) {
    final polls = context.campus.polls;
    // One question at a time: the class sees only the running one.
    for (final p in polls.forSection(_section)) {
      if (p.open && p.byId == context.me.id) polls.close(p.id);
    }
    final poll = polls.ask(
      byId: context.me.id,
      section: _section,
      question: question,
      options: options,
    );
    Buzz.thud(context);
    context.goOn(AppLink(LinkKind.poll, poll.id), PollPage(poll.id));
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final store = context.watch<PollStore>();
    final now = context.watchNow();
    final me = context.me;
    final sections = taughtBy(context.campus.timetable, me.id).keys;
    final running = store.liveFor(_section);
    final before = [
      for (final p in store.all)
        if (p.byId == me.id && p.section == _section && p != running) p,
    ];
    return CampusPage(
      title: 'Ask the class',
      footer: CampusButton(
        'Ask $_section',
        icon: Icons.campaign_rounded,
        onTap: _complete ? () => _ask(_question.text.trim(), _written) : null,
      ),
      children: [
        const SizedBox(height: 4),
        ChoiceBar(
          options: {for (final s in sections) s: s},
          value: _section,
          onChanged: (s) => setState(() => _section = s),
        ),
        if (running != null) ...[
          const SizedBox(height: 14),
          CampusRow(
            title: running.question,
            sub: '$_section is answering this now. A new question stops it.',
            trailing: const Pill('Running', tone: PillTone.bloom),
            onTap: () => context.openLink(AppLink(LinkKind.poll, running.id)),
            rule: false,
          ),
        ],
        SectionHead('Ask with one tap', top: running == null ? Gap.section : 14),
        for (final (q, o) in _ready) _ReadyStrip(q, o, onTap: () => _ask(q, o)),
        const SectionHead('Or write your own'),
        _Preview(question: _question.text, options: [for (final o in _options) o.text]),
        const SizedBox(height: 18),
        CampusField(
          label: 'Question',
          controller: _question,
          hint: 'What does a queue give you first?',
          maxLength: 90,
          lines: 2,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        for (final (i, o) in _options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: CampusField(
                    label: 'Answer ${i + 1}',
                    controller: o,
                    hint: const [
                      'The oldest item',
                      'The newest item',
                      'The smallest item',
                      'Any of them',
                    ][i],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (i > 1) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: RoundButton(
                      Icons.close_rounded,
                      label: 'Remove answer ${i + 1}',
                      onTap: () => _drop(i),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (_options.length < 4)
          Align(
            alignment: Alignment.centerLeft,
            child: CampusButton(
              'Add an answer',
              icon: Icons.add_rounded,
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: () => setState(() => _options.add(TextEditingController())),
            ),
          ),
        if (before.isNotEmpty) ...[
          const SectionHead('Asked before'),
          for (final (i, p) in before.indexed)
            CampusRow(
              key: ValueKey(p.id),
              title: p.question,
              sub: '${Fmt.plural(p.votes.length, 'answer')}, ${Fmt.ago(p.at, now)}',
              trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
              onTap: () => context.openLink(AppLink(LinkKind.poll, p.id)),
              rule: i < before.length - 1,
            ),
        ],
      ],
    );
  }

  void _drop(int i) => setState(() {
    final gone = _options.removeAt(i);
    // The text field still uses its controller until this frame is over.
    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
  });
}

/// A question that needs no typing, on its own strip of board.
class _ReadyStrip extends StatelessWidget {
  const _ReadyStrip(this.question, this.options, {required this.onTap});
  final String question;
  final List<String> options;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Press(
        onTap: onTap,
        hint: 'Asks the class right away',
        child: DecoratedBox(
          decoration: BoxDecoration(color: look.board, borderRadius: BorderRadius.circular(12)),
          child: ChalkGrain(
            board: look.board,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ChalkText(question, size: 19, weight: 660, lines: 2),
                        const SizedBox(height: 2),
                        ChalkText(options.join(', '), size: 15, lines: 2),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.send_rounded, size: 21, color: HallPalette.yellowChalk),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How the question will look to the class.
class _Preview extends StatelessWidget {
  const _Preview({required this.question, required this.options});
  final String question;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    final faint = HallPalette.chalk.withValues(alpha: .74);
    return Container(
      decoration: BoxDecoration(
        color: look.board,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: look.frameLight, width: 7),
      ),
      child: ChalkGrain(
        board: look.board,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChalkText(
                question.trim().isEmpty ? 'Your question goes here' : question,
                size: 23,
                weight: 680,
                lines: 4,
                color: question.trim().isEmpty ? faint : HallPalette.chalk,
              ),
              const SizedBox(height: 10),
              for (final (i, o) in options.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: ChalkText(
                    '${'abcd'[i]})  $o',
                    size: 17,
                    lines: 2,
                    color: o.trim().isEmpty ? faint : HallPalette.chalk,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
