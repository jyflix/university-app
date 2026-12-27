import '../../../core/core.dart';
import '../hall/hall_rows.dart';
import '../people/student_page.dart';
import '../today/lesson.dart';
import 'register_hands.dart';

/// The register as names and four boxes, the way it looks on paper.
class RegisterList extends StatelessWidget {
  const RegisterList(this.lesson, {super.key});
  final Lesson lesson;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 4),
      Wrap(
        spacing: 16,
        runSpacing: 6,
        children: [
          for (final m in Mark.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(m.icon, size: 16, color: context.hues.inkSoft),
                const SizedBox(width: 5),
                Text(m.label, style: T.small.tint(context.hues.inkSoft)),
              ],
            ),
        ],
      ),
      const SizedBox(height: 8),
      for (final (i, p) in lesson.people.indexed)
        _Line(lesson, p, last: i == lesson.people.length - 1),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(this.lesson, this.person, {required this.last});
  final Lesson lesson;
  final Person person;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final store = context.campus.attendance;
    final mark = lesson.register?.marks[person.id];
    final open = lesson.stage == LessonStage.taking;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: h.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Press(
                onTap: () => context.push(StudentPage(person.id)),
                give: .98,
                child: Row(
                  children: [
                    FaceAvatar.of(person, size: 40),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.lead.size(15.5),
                          ),
                          Text(
                            absence(context, person, lesson.session!) ?? 'Roll ${person.roll}',
                            style: T.tiny.tint(h.inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (final m in Mark.values)
              _Box(
                m,
                on: mark == m,
                name: person.first,
                onTap: open
                    ? () => mark == m
                          ? store.unmark(lesson.session!, person.id)
                          : store.mark(lesson.session!, person.id, m)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// One box of the register, filled when it applies.
class _Box extends StatelessWidget {
  const _Box(this.mark, {required this.on, required this.name, required this.onTap});
  final Mark mark;
  final bool on;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final (fill, ink) = switch (mark) {
      Mark.present => (h.good, h.goodWash),
      Mark.late => (h.warn, h.warnWash),
      Mark.absent => (h.bad, h.badWash),
      Mark.excused => (h.inkSoft, h.ground),
    };
    return Press(
      onTap: onTap,
      selected: on,
      label: '$name: ${mark.label.toLowerCase()}',
      give: .86,
      child: SizedBox(
        width: 41,
        height: 46,
        child: Center(
          child: AnimatedContainer(
            duration: context.motion(Moves.quick),
            width: 34,
            height: 34,
            decoration: ShapeDecoration(color: on ? fill : h.well, shape: Corners.soft(11)),
            child: Icon(mark.icon, size: 18, color: on ? ink : h.inkFaint),
          ),
        ),
      ),
    );
  }
}
