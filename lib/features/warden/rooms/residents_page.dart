import '../../../core/core.dart';
import '../round/roll_call.dart';
import 'room_page.dart';

/// Everyone in the house, floor by floor, with a search over names, rooms and
/// phones.
class ResidentsPage extends StatefulWidget {
  const ResidentsPage({super.key});

  @override
  State<ResidentsPage> createState() => _ResidentsPageState();
}

class _ResidentsPageState extends State<ResidentsPage> {
  final _search = TextEditingController();
  String get _query => _search.text;

  /// 0 is the whole house.
  int _floor = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _everyone() => setState(() {
    _search.clear();
    _floor = 0;
  });

  bool _fits(Person p, String? guardian) {
    if (_floor > 0 && !p.room!.startsWith('$_floor')) return false;
    final q = _query.trim().toLowerCase();
    return finds(q, p.name) ||
        p.room!.startsWith(q) ||
        p.phone.replaceAll(' ', '').startsWith(q.replaceAll(' ', '')) ||
        finds(q, guardian ?? '');
  }

  @override
  Widget build(BuildContext context) {
    context.watch<HostelStore>();
    context.watch<OutpassStore>();
    context.watchNow();
    final c = context.campus;
    final floors = <int, List<Person>>{};
    for (final p in [...c.hostel.residents]..sort((a, b) => a.room!.compareTo(b.room!))) {
      if (_fits(p, c.people.find(p.guardianId)?.name)) {
        (floors[int.parse(p.room![0])] ??= []).add(p);
      }
    }
    return CampusPage(
      title: 'Residents',
      children: [
        SearchField(
          hint: 'Name, room or phone',
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        ChoiceWrap(
          scroll: true,
          options: {
            0: 'All floors',
            for (var f = 1; f <= HostelStore.floors; f++) f: HostelStore.floorName(f),
          },
          isOn: (f) => f == _floor,
          onTap: (f) => setState(() => _floor = f),
        ),
        if (floors.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: EmptyState(
              title: 'Nobody by that name',
              line: 'Try a room number, like 304, or fewer letters.',
              action: 'Show everyone',
              onAction: _everyone,
            ),
          ),
        for (final MapEntry(key: floor, value: people) in floors.entries) ...[
          SectionHead(
            HostelStore.floorName(floor),
            trailing: Text('${people.length}', style: T.figureSmall.tint(context.hues.inkSoft)),
          ),
          for (final (i, p) in people.indexed)
            _Row(
              p,
              key: ValueKey(p.id),
              first: i == 0 || people[i - 1].room != p.room,
              rule: i < people.length - 1,
            ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.person, {super.key, required this.first, required this.rule});
  final Person person;

  /// Whether this is the first person of a room. Only that row has the number.
  final bool first;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, p = person;
    final guardian = c.people.find(p.guardianId);
    return CampusRow(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 42,
            child: first
                ? Text(p.room!, textScaler: TextScaler.noScaling, style: T.figure.size(20))
                : null,
          ),
          FaceAvatar.of(
            p,
            size: 44,
            ring: c.hostel.presenceOf(p.id) == Presence.late ? context.hues.warn : null,
          ),
        ],
      ),
      title: p.name,
      sub: '${whereIs(c, p)}\n${p.phone}${guardian == null ? '' : ', guardian ${guardian.name}'}',
      subLines: 3,
      trailing: RoundButton(
        Icons.call_rounded,
        label: 'Call ${p.first}',
        onTap: () => context.call(p),
      ),
      onTap: () => context.push(RoomPage(p.room!)),
      rule: rule,
    );
  }
}
