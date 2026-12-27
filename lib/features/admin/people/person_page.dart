import '../../../core/core.dart';
import '../classes/class_sheet.dart';
import '../classes/classes_page.dart';
import '../pulse/parts.dart';
import 'lately.dart';

/// One person as the registrar sees them: who they are, how to reach them,
/// whether they have access, and what they did lately.
class PersonPage extends StatelessWidget {
  const PersonPage(this.id, {super.key});
  final String id;

  void _access(BuildContext context, Person p, bool on) {
    context.campus.people.setActive(p.id, on);
    say(
      context,
      on ? '${p.first} has access again' : 'Access is paused for ${p.first}',
      icon: on ? Icons.lock_open_rounded : Icons.pause_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PeopleStore>().find(id);
    if (p == null) {
      return const GonePage(
        title: 'Person',
        line: 'This person is not in the directory any more.',
        action: 'Look for someone',
        link: AppLink(LinkKind.person),
      );
    }
    final h = context.hues, people = context.campus.people;
    final look = RoleLook.of(p.role), self = p.id == context.me.id;
    final back = h.dark ? Color.lerp(look.field, const Color(0xFF130D20), .74)! : look.field;
    final ink = back.computeLuminance() > .25 ? Hues.slipInk : const Color(0xFFFFF4E2);
    context.watch<TimetableStore>();
    final classes = [
      for (final s in classesOn(context.campus, context.campus.clock.today))
        if (s.teacherId == p.id) s,
    ];
    final close = [p.guardianId, p.wardId].nonNulls.map(people.find).nonNulls.toList();
    return ScenePage(
      title: p.styled,
      ink: ink,
      height: 440,
      headline: SceneTitle(p.styled, above: p.role.label, below: p.title, ink: ink, size: 32),
      scene: (context, clear) => _Portrait(p, clear: clear, back: back),
      children: [
        const SizedBox(height: 16),
        if (!self)
          Row(
            children: [
              Expanded(
                child: CampusButton(
                  'Call',
                  icon: Icons.call_rounded,
                  tone: Tone.quiet,
                  onTap: () => context.call(p),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampusButton(
                  'Write',
                  icon: Icons.chat_bubble_rounded,
                  tone: Tone.quiet,
                  onTap: () => context.writeTo(p),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        SwitchRow(
          title: 'Access',
          sub: _consequence(p, self),
          value: p.active,
          rule: false,
          onChanged: self ? null : (on) => _access(context, p, on),
        ),
        const SectionHead('On file'),
        Fact('Card', p.cardNo),
        if (p.phone.isNotEmpty) Fact('Phone', p.phone),
        if (p.section != null) Fact('Section', '${p.section}, roll ${p.roll}'),
        if (p.room != null) Fact('Hostel room', p.room!),
        for (final other in close)
          CampusRow(
            leading: FaceAvatar.of(other),
            title: other.styled,
            sub: other.title,
            rule: false,
            onTap: () => context.push(PersonPage(other.id)),
            trailing: Icon(Icons.chevron_right_rounded, color: h.inkSoft),
          ),
        if (p.section case final s?)
          CampusRow(
            leading: const GlyphDisc(Icons.meeting_room_rounded),
            title: 'Classes of $s',
            rule: false,
            onTap: () => context.push(ClassesPage(section: s)),
            trailing: Icon(Icons.chevron_right_rounded, color: h.inkSoft),
          ),
        if (classes.isNotEmpty) ...[
          const SectionHead('Teaches today'),
          for (final (i, s) in classes.indexed)
            CampusRow(
              title: s.course.name,
              sub: '${Fmt.time(s.start)}, ${s.slot.section}, ${s.room}',
              rule: i < classes.length - 1,
              onTap: () => showClass(context, s),
              trailing: s.cancelled
                  ? const Pill('Cancelled', tone: PillTone.bad, icon: Icons.close_rounded)
                  : null,
            ),
        ],
        Lately(p),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_rounded, size: 18, color: h.inkSoft),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Visits to ${University.clinic} are private. You cannot see them here.',
                style: T.small.tint(h.inkSoft),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _consequence(Person p, bool self) {
    if (self) return 'This is you. Someone else has to pause it.';
    return p.active
        ? 'Pausing it hides ${p.first} from the directory and closes the library card. Nothing is deleted.'
        : 'Paused. ${p.first} is not in the directory and cannot borrow books. Everything is kept.';
  }
}

/// The person in front of the flower of their role. While their access is
/// paused the flower folds its petals and the person sleeps.
class _Portrait extends StatelessWidget {
  const _Portrait(this.p, {required this.clear, required this.back});
  final Person p;
  final double clear;
  final Color back;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight, room = h - clear;
      final look = RoleLook.of(p.role), deep = Color.lerp(back, Hues.slipInk, .13)!;
      final tall = room * .84;
      return ColoredBox(
        color: back,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          fit: StackFit.expand,
          children: [
            Positioned(
              left: -40,
              right: -40,
              bottom: -60,
              height: 60 + room * .3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: deep,
                  borderRadius: BorderRadius.vertical(top: Radius.elliptical(w * .7, 50)),
                ),
              ),
            ),
            Positioned(
              left: w / 2 - room * .52,
              top: clear + room * .08,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: p.active ? 1 : .3),
                duration: context.motion(const Duration(milliseconds: 900)),
                curve: Moves.ease,
                builder: (context, open, _) =>
                    Blossom(look.flower, size: room * 1.04, open: open, sway: true),
              ),
            ),
            SceneFigure(
              p.face,
              seed: stableHash(p.id),
              at: Offset(w / 2, h - room * .1),
              height: tall,
              asleep: !p.active,
              label: p.styled,
            ),
          ],
        ),
      );
    },
  );
}
