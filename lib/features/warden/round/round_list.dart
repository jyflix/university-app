import '../../../core/core.dart';
import '../house/house_look.dart';
import 'roll_call.dart';

/// Roll call as a list, for those who would rather not sweep over windows.
class RoundList extends StatelessWidget {
  const RoundList({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<HostelStore>();
    final c = context.campus;
    final roll = RollCall(c);
    final people = [...c.hostel.residents]..sort((a, b) => a.room!.compareTo(b.room!));
    // As dark as the round it is opened from.
    return Theme(
      data: campusTheme(Role.warden, Brightness.dark),
      child: CampusPage(
        title: 'Roll call',
        lead: '${roll.counted} of ${roll.total} counted. Tap a name when you see them, and once more if they are not in.',
        slivers: [
          for (var f = 1; f <= HostelStore.floors; f++)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              sliver: SliverList.list(children: [
                SectionHead(floorName(f), top: f == 1 ? 6 : Gap.section),
                for (final p in people) if (p.room!.startsWith('$f')) _Name(p),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name(this.person);
  final Person person;

  @override
  Widget build(BuildContext context) {
    final hostel = context.campus.hostel;
    final out = hostel.presenceOf(person.id) == Presence.out;
    final mark = hostel.rollOf(person.id);
    return CampusRow(
      leading: FaceAvatar.of(person, size: 40),
      title: '${person.name}, ${person.room}',
      sub: out ? whereIs(context.campus, person) : null,
      faint: out,
      trailing: Swap(
        alignment: Alignment.centerRight,
        child: Pill(
          key: ValueKey((mark, out)),
          out ? 'Excused' : (mark == null ? 'Not counted' : (mark ? 'In' : 'Not in')),
          tone: out || mark == null ? PillTone.plain : (mark ? PillTone.good : PillTone.warn),
        ),
      ),
      onTap: out
          ? null
          : () {
              Buzz.tick(context);
              hostel.tick(person.id, present: mark != true);
            },
    );
  }
}
