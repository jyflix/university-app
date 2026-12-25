import '../../../../core/core.dart';
import 'pens.dart';

/// One assignment on paper. Handing it in folds the sheet into a plane that
/// flies to the teacher; it comes back with red pen on it.
class AssignmentPage extends StatefulWidget {
  const AssignmentPage(this.id, {super.key});
  final String id;

  @override
  State<AssignmentPage> createState() => _AssignmentPageState();
}

class _AssignmentPageState extends State<AssignmentPage> {
  final _note = TextEditingController();
  final _scroll = ScrollController();
  final _sheet = GlobalKey();
  final _face = GlobalKey();
  final _choices = GlobalKey();
  final _stage = GlobalKey();
  bool _choosing = false;
  String? _file;

  /// Where the plane starts and lands, while it is in the air.
  ({Rect from, Offset to})? _flight;
  int _landings = 0;

  @override
  void dispose() {
    _note.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Rect _boxOf(GlobalKey key) {
    final box = key.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero, ancestor: _stage.currentContext!.findRenderObject()) & box.size;
  }

  void _choose() {
    setState(() => _choosing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _choices.currentContext;
      if (at != null && at.mounted) Scrollable.ensureVisible(at, alignment: .1, duration: context.motion(const Duration(milliseconds: 460)), curve: Curves.easeOutCubic);
    });
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (context.calm) return _landed();
    if (_scroll.offset > 0) await _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    if (!mounted) return;
    Buzz.thud(context);
    setState(() => _flight = (from: _boxOf(_sheet), to: _boxOf(_face).center));
  }

  void _landed() {
    if (!mounted) return;
    context.campus.work.submit(widget.id, context.me.id, fileName: _file!, note: _note.text.trim());
    Buzz.thud(context);
    setState(() {
      _flight = null;
      _choosing = false;
      _landings++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<WorkStore>();
    if (!context.campus.has(AppLink(LinkKind.work, widget.id))) return const GonePage(title: 'Work', line: 'This work was taken back.', action: 'See all work', link: AppLink(LinkKind.work));
    final now = context.watchNow();
    final a = store.byId(widget.id);
    final me = context.me;
    final state = store.stateOf(a, me.id);
    final handed = store.submission(a.id, me.id);
    final course = context.campus.timetable.course(a.code);
    final teacher = context.campus.people.byId(course.teacherId);
    final flying = _flight != null;
    return Stack(key: _stage, fit: StackFit.expand, children: [
      CampusPage(
        title: a.title,
        controller: _scroll,
        footer: switch (state) {
          WorkState.open when !_choosing => CampusButton('Hand it in', onTap: _choose),
          WorkState.open => CampusButton('Fold it and send', icon: Icons.send_rounded, busy: flying, onTap: _file == null ? null : _send),
          _ => null,
        },
        children: [
          _Recipient(face: _face, teacher: teacher, course: course, jumps: _landings),
          const SizedBox(height: 14),
          // Gone the moment the plane is made of it, back once it has landed.
          AnimatedOpacity(key: _sheet, duration: flying ? Duration.zero : context.motion(Moves.brisk), opacity: flying ? 0 : 1, child: _Sheet(a: a, course: course, teacher: teacher, handed: handed)),
          // Only the sheet and the face it flies to stay in sight.
          AnimatedOpacity(
            duration: context.motion(const Duration(milliseconds: 260)),
            opacity: flying ? 0 : 1,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 22),
              if (state == WorkState.open || state == WorkState.missed) _Deadline(a: a, now: now, tone: context.hues.tone(course.tone)),
              if (state == WorkState.open)
                Fold(
                  open: _choosing,
                  child: _Choices(
                    key: _choices,
                    files: _filesFor(a, me),
                    chosen: _file,
                    note: _note,
                    onChoose: (f) => setState(() => _file = f),
                  ),
                ),
              if (handed != null) _Handed(a: a, handed: handed, teacher: teacher, now: now),
            ]),
          ),
        ],
      ),
      if (_flight case final f?) Positioned.fill(child: PlaneFlight(from: f.from, to: f.to, tone: context.hues.tone(course.tone), onDone: _landed)),
    ]);
  }

  /// Files that could plausibly be on the phone for this piece of work.
  static List<String> _filesFor(Assignment a, Person me) {
    final slug = a.title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
    final code = a.code.startsWith('CS');
    return ['${slug}_${me.first.toLowerCase()}.pdf', if (code) '$slug.zip' else '$slug.docx', 'notebook_photos.pdf'];
  }
}

/// Who gets it. The face jumps when a plane lands there.
class _Recipient extends StatelessWidget {
  const _Recipient({required this.face, required this.teacher, required this.course, required this.jumps});

  /// Marks where the plane has to go.
  final GlobalKey face;
  final Person teacher;
  final Course course;
  final int jumps;

  @override
  Widget build(BuildContext context) => Row(children: [
        KeyedSubtree(
          key: face,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(jumps),
            tween: Tween(begin: jumps == 0 ? 1 : 1.3, end: 1),
            duration: context.motion(const Duration(milliseconds: 600)),
            curve: Moves.bouncy,
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: FaceAvatar.of(teacher, size: 44),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(teacher.styled, style: T.lead),
            Text(course.name, style: T.small.tint(context.hues.inkSoft)),
          ]),
        ),
        RoundButton(Icons.chat_bubble_rounded, label: 'Write to ${teacher.styled}', onTap: () => context.writeTo(teacher)),
      ]);
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.a, required this.course, required this.teacher, required this.handed});
  final Assignment a;
  final Course course;
  final Person teacher;
  final Submission? handed;

  @override
  Widget build(BuildContext context) {
    final marked = handed?.marked ?? false;
    return Slip(
      paper: Paper.white,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SlipHead(title: 'Assignment', number: '${a.points} marks', issuer: 'Set ${Fmt.date(a.postedAt)}'),
        const SizedBox(height: 14),
        Text(a.brief, style: T.body.size(17).tint(Hues.slipInk)),
        if (handed case final s? when s.fileName.isNotEmpty) ...[
          const SizedBox(height: 18),
          const DottedRule(),
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.attach_file_rounded, size: 20, color: Hues.slipInkSoft),
            const SizedBox(width: 6),
            Expanded(child: Text(s.fileName, style: T.body.weight(600).tint(Hues.slipInk))),
          ]),
          if (s.note.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 26, top: 2), child: Text(s.note, style: T.small.tint(Hues.slipInkSoft))),
        ],
        if (marked) ...[
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: handed!.feedback == null || handed!.feedback!.isEmpty ? const SizedBox() : PenLine(handed!.feedback!)),
            const SizedBox(width: 12),
            RedMark(key: ValueKey(handed!.score), score: handed!.score!, of: a.points),
          ]),
        ],
      ]),
    );
  }
}

class _Deadline extends StatelessWidget {
  const _Deadline({required this.a, required this.now, required this.tone});
  final Assignment a;
  final DateTime now;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final left = a.due.difference(now);
    final whole = a.due.difference(a.postedAt).inMinutes;
    if (left.isNegative) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Too late to hand in', style: T.title.size(23)),
        const SizedBox(height: 4),
        Text('It was due ${Fmt.dayTimeIn(a.due, now)}. Write to the teacher and explain.', style: T.body.tint(h.inkSoft)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(left.inHours < 48 ? '${Fmt.span(left)} left' : '${left.inDays} days left', style: T.title.size(23).tint(left.inHours < 24 ? h.bad : h.ink)),
      const SizedBox(height: 2),
      Text('Due ${Fmt.dayTimeIn(a.due, now)}', style: T.body.tint(h.inkSoft)),
      const SizedBox(height: 14),
      PencilTimer(left: whole <= 0 ? 0 : (left.inMinutes / whole).clamp(0, 1), tone: tone),
    ]);
  }
}

class _Choices extends StatelessWidget {
  const _Choices({super.key, required this.files, required this.chosen, required this.note, required this.onChoose});
  final List<String> files;
  final String? chosen;
  final TextEditingController note;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Which file?'),
      for (final (i, f) in files.indexed)
        CampusRow(
          title: f,
          rule: i < files.length - 1,
          leading: Icon(f.endsWith('.zip') ? Icons.folder_zip_rounded : (f.startsWith('notebook') ? Icons.photo_library_rounded : Icons.description_rounded), color: h.inkSoft, size: 26),
          trailing: AnimatedSwitcher(
            duration: context.motion(Moves.quick),
            transitionBuilder: (child, t) => ScaleTransition(scale: t, child: child),
            child: Icon(chosen == f ? Icons.check_circle_rounded : Icons.circle_outlined, key: ValueKey(chosen == f), color: chosen == f ? h.bloomText : h.line, size: 26),
          ),
          onTap: () => onChoose(f),
        ),
      const SizedBox(height: 6),
      Text('Example files. Nothing on your phone is read.', style: T.small.tint(h.inkSoft)),
      const SizedBox(height: 18),
      CampusField(label: 'A note to the teacher', hint: 'Only if something needs saying', controller: note, lines: 2, maxLength: 140),
    ]);
  }
}

/// What happens to work that has left the desk.
class _Handed extends StatelessWidget {
  const _Handed({required this.a, required this.handed, required this.teacher, required this.now});
  final Assignment a;
  final Submission handed;
  final Person teacher;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final early = a.due.isAfter(now);
    if (handed.marked) {
      return Text('Handed in ${Fmt.dayTimeIn(handed.at, now)}.', style: T.body.tint(h.inkSoft));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('On the teacher’s desk', style: T.title.size(23)),
      const SizedBox(height: 4),
      Text(early ? 'Handed in ${Fmt.ago(handed.at, now)}. You can swap it until\u00A0${Fmt.dayTimeIn(a.due, now).replaceAll(' ', '\u00A0')}.' : 'Handed in ${Fmt.dayTimeIn(handed.at, now)}. The deadline has passed, so it stays there.', style: T.body.tint(h.inkSoft)),
      const SizedBox(height: 18),
      if (teacher.id == Cast.teacher) Handoff(to: Role.teacher, doing: 'to mark it', link: AppLink(LinkKind.work, a.id)),
      if (early) ...[
        const SizedBox(height: 10),
        CampusButton(
          'Take it back',
          tone: Tone.ghost,
          onTap: () async {
            final store = context.campus.work;
            final me = context.me.id;
            if (await confirm(context, title: 'Take ${a.title} back?', line: 'You can hand it in again until ${Fmt.dayTimeIn(a.due, now)}.', yes: 'Take it back')) store.withdraw(a.id, me);
          },
        ),
      ],
    ]);
  }
}
