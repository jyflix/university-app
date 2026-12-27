import '../../../../core/core.dart';
import 'pencil_timer.dart';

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
  final _scroll = PageScroll();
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

  /// The box of the widget with [key], measured from the corner of the page. Null
  /// when the widget is not built, because it is scrolled out of view.
  Rect? _boxOf(GlobalKey key) => switch (key.currentContext?.findRenderObject()) {
    final RenderBox box =>
      box.localToGlobal(Offset.zero, ancestor: _stage.currentContext!.findRenderObject()) &
          box.size,
    _ => null,
  };

  void _choose() {
    setState(() => _choosing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _choices.currentContext;
      if (at != null && at.mounted) {
        Scrollable.ensureVisible(
          at,
          alignment: .1,
          duration: context.motion(const Duration(milliseconds: 460)),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (context.calm) return _landed();
    if (_scroll.offset > 0) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    if (!mounted || _flight != null) return;
    final from = _boxOf(_sheet), to = _boxOf(_face);
    // The sheet or the face is out of view, so no plane can fly. The work is
    // handed in all the same.
    if (from == null || to == null) return _landed();
    Buzz.thud(context);
    setState(() => _flight = (from: from, to: to.center));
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
    if (!context.campus.has(AppLink(LinkKind.work, widget.id))) {
      return const GonePage(
        title: 'Work',
        line: 'This work was taken back.',
        action: 'See all work',
        link: AppLink(LinkKind.work),
      );
    }
    final now = context.watchNow();
    final a = store.byId(widget.id);
    final me = context.me;
    final state = store.stateOf(a, me.id);
    final handed = store.submission(a.id, me.id);
    final course = context.campus.timetable.course(a.code);
    final teacher = context.campus.people.byId(course.teacherId);
    final flying = _flight != null;
    return Stack(
      key: _stage,
      fit: StackFit.expand,
      children: [
        CampusPage(
          title: a.title,
          controller: _scroll,
          footer: switch (state) {
            WorkState.open || WorkState.late when !_choosing => CampusButton(
              state == WorkState.late ? 'Hand it in late' : 'Hand it in',
              onTap: _choose,
            ),
            WorkState.open || WorkState.late => CampusButton(
              'Fold it and send',
              icon: Icons.send_rounded,
              busy: flying,
              onTap: _file == null ? null : _send,
            ),
            _ => null,
          },
          children: [
            _Recipient(face: _face, teacher: teacher, course: course, jumps: _landings),
            const SizedBox(height: 14),
            // The sheet disappears when the plane starts, because it is folded from
            // it, and comes back once the plane has landed.
            AnimatedOpacity(
              key: _sheet,
              duration: flying ? Duration.zero : context.motion(Moves.brisk),
              opacity: flying ? 0 : 1,
              child: AssignmentSlip(a, handed: handed),
            ),
            // Only the sheet and the face it flies to stay in sight.
            AnimatedOpacity(
              duration: context.motion(const Duration(milliseconds: 260)),
              opacity: flying ? 0 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 22),
                  if (handed == null)
                    _Deadline(
                      a: a,
                      teacher: teacher,
                      now: now,
                      tone: context.hues.tone(course.tone),
                    ),
                  if (state == WorkState.open || state == WorkState.late)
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
                ],
              ),
            ),
          ],
        ),
        if (_flight case final f?)
          Positioned.fill(
            child: PlaneFlight(
              from: f.from,
              to: f.to,
              tone: context.hues.tone(course.tone),
              onDone: _landed,
            ),
          ),
      ],
    );
  }

  /// Made-up names of files to choose from, as they could be on the student's
  /// phone for this piece of work.
  static List<String> _filesFor(Assignment a, Person me) {
    final slug = a.title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
    final code = a.code.startsWith('CS');
    return [
      '${slug}_${me.first.toLowerCase()}.pdf',
      if (code) '$slug.zip' else '$slug.docx',
      'notebook_photos.pdf',
    ];
  }
}

/// The teacher who gets the work. The face jumps when a plane lands on it.
class _Recipient extends StatelessWidget {
  const _Recipient({
    required this.face,
    required this.teacher,
    required this.course,
    required this.jumps,
  });

  /// The key of the face, which tells the page where the plane has to land.
  final GlobalKey face;
  final Person teacher;
  final Course course;

  /// How many planes have landed. The face jumps when the number changes.
  final int jumps;

  @override
  Widget build(BuildContext context) => Row(
    children: [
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(teacher.styled, style: T.lead),
            Text(course.name, style: T.small.tint(context.hues.inkSoft)),
          ],
        ),
      ),
      RoundButton(
        Icons.chat_bubble_rounded,
        label: 'Write to ${teacher.styled}',
        onTap: () => context.writeTo(teacher),
      ),
    ],
  );
}

class _Deadline extends StatelessWidget {
  const _Deadline({required this.a, required this.teacher, required this.now, required this.tone});
  final Assignment a;
  final Person teacher;
  final DateTime now;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final left = a.due.difference(now);
    final whole = a.due.difference(a.postedAt).inMinutes;
    if (a.lateAt(now) case final late?) {
      final shut = a.shut.isBefore(now);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shut ? 'Too late to hand in' : late,
            style: T.title.size(23).tint(shut ? h.ink : h.bad),
          ),
          const SizedBox(height: 4),
          Text(
            'It was due ${Fmt.dayTimeIn(a.due, now)}. ${shut ? 'Write to ${teacher.styled} and explain.' : '${teacher.styled} still takes it until ${Fmt.dayIn(a.shut, now)}, and sees that it is late.'}',
            style: T.body.tint(h.inkSoft),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          left.inHours < 48 ? '${Fmt.span(left)} left' : '${left.inDays} days left',
          style: T.title.size(23).tint(left.inHours < 24 ? h.bad : h.ink),
        ),
        const SizedBox(height: 2),
        Text('Due ${Fmt.dayTimeIn(a.due, now)}', style: T.body.tint(h.inkSoft)),
        const SizedBox(height: 14),
        PencilTimer(left: whole <= 0 ? 0 : (left.inMinutes / whole).clamp(0, 1), tone: tone),
      ],
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    super.key,
    required this.files,
    required this.chosen,
    required this.note,
    required this.onChoose,
  });
  final List<String> files;
  final String? chosen;
  final TextEditingController note;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Which file?'),
        for (final (i, f) in files.indexed)
          CampusRow(
            title: f,
            rule: i < files.length - 1,
            leading: Icon(
              f.endsWith('.zip')
                  ? Icons.folder_zip_rounded
                  : (f.startsWith('notebook')
                        ? Icons.photo_library_rounded
                        : Icons.description_rounded),
              color: h.inkSoft,
              size: 26,
            ),
            trailing: AnimatedSwitcher(
              duration: context.motion(Moves.quick),
              transitionBuilder: (child, t) => ScaleTransition(scale: t, child: child),
              child: Icon(
                chosen == f ? Icons.check_circle_rounded : Icons.circle_outlined,
                key: ValueKey(chosen == f),
                color: chosen == f ? h.bloomText : h.line,
                size: 26,
              ),
            ),
            onTap: () => onChoose(f),
          ),
        const SizedBox(height: 6),
        Text('Example files. Nothing on your phone is read.', style: T.small.tint(h.inkSoft)),
        const SizedBox(height: 18),
        CampusField(
          label: 'A note to the teacher',
          hint: 'Only if something needs saying',
          controller: note,
          lines: 2,
          maxLength: 140,
        ),
      ],
    );
  }
}

/// What has happened to the work since it was handed in.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('On the teacher’s desk', style: T.title.size(23)),
        const SizedBox(height: 4),
        Text(
          early
              ? 'Handed in ${Fmt.ago(handed.at, now)}. You can swap it until\u00A0${Fmt.dayTimeIn(a.due, now).replaceAll(' ', '\u00A0')}.'
              : 'Handed in ${Fmt.dayTimeIn(handed.at, now)}. The deadline has passed, so it stays there.',
          style: T.body.tint(h.inkSoft),
        ),
        const SizedBox(height: 18),
        if (teacher.id == Cast.teacher)
          Handoff(to: Role.teacher, doing: 'to mark it', link: AppLink(LinkKind.work, a.id)),
        if (early) ...[
          const SizedBox(height: 10),
          CampusButton(
            'Take it back',
            tone: Tone.ghost,
            onTap: () async {
              final store = context.campus.work;
              final me = context.me.id;
              if (await confirm(
                context,
                title: 'Take ${a.title} back?',
                line: 'You can hand it in again until ${Fmt.dayTimeIn(a.due, now)}.',
                yes: 'Take it back',
              )) {
                store.withdraw(a.id, me);
              }
            },
          ),
        ],
      ],
    );
  }
}
