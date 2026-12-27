import 'dart:async';

import '../../../core/core.dart';
import '../../shared/places/notices/bouquet.dart';
import '../classes/classes_page.dart';
import '../pulse/parts.dart';
import 'person_page.dart';
import 'pond.dart';

/// Everyone at the university: a search, and a pond with a flower for every
/// role. Touching a flower lists the people of that role.
class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  Role? _role;
  String? _section;
  String _query = '';
  final _head = GlobalKey();

  /// Chooses the flower of [r], or lets go of it when it was chosen already. The
  /// list of people begins below the pond, so the page scrolls to it.
  void _choose(Role r) {
    setState(() {
      _role = _role == r ? null : r;
      _section = null;
    });
    if (_role == null) return;
    afterFrame(this, () {
      if (_head.currentContext case final head?) {
        unawaited(
          Scrollable.ensureVisible(
            head,
            alignment: .5,
            duration: context.motion(Moves.settle),
            curve: Moves.ease,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, store = context.watch<PeopleStore>(), now = context.watchNow();
    final all = [...store.all];
    final counts = {for (final r in Role.values) r: all.where((p) => p.role == r).length};
    final rows = _query.isNotEmpty
        ? _found(context, store)
        : (_role == null ? _everyone(context, all) : _group(context, all));
    return CampusPage(
      title: 'People',
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 4, Gap.page, 14),
          sliver: SliverList.list(
            children: [
              SearchField(
                hint: 'Name, title, section or room',
                onChanged: (q) => setState(() => _query = q.trim()),
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: Resize(
            child: _query.isNotEmpty
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Pond(
                        counts: counts,
                        chosen: _role,
                        onRole: _choose,
                        hour: now.hour + now.minute / 60,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Gap.page, 8, Gap.page, 0),
                        child: Text(
                          _role == null
                              ? '${all.length} people. Touch a flower to see who they are.'
                              : '${RoleLook.of(_role!).flowerName} is for ${groupOf(_role!).toLowerCase()}. Tap it again to go back.',
                          style: T.small.tint(h.inkSoft),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          sliver: GlideList(children: rows),
        ),
      ],
    );
  }

  List<Widget> _found(BuildContext context, PeopleStore store) {
    final found = store.search(_query);
    return [
      if (found.isEmpty)
        const EmptyState(
          title: 'Nobody by that name',
          line: 'Try a first name, a section such as CS-2A, or a room.',
          compact: true,
        )
      else
        SectionHead(Fmt.plural(found.length, 'person', 'people')),
      ..._rows(found),
    ];
  }

  List<Widget> _everyone(BuildContext context, List<Person> all) {
    final h = context.hues;
    final paused = [
      for (final p in all)
        if (!p.active) p,
    ];
    final today = classesOn(context.campus, context.campus.clock.today).length;
    return [
      if (paused.isNotEmpty) ...[const SectionHead('Access paused'), ..._rows(paused)],
      const SectionHead('Sections'),
      for (final s in sections)
        CampusRow(
          key: ValueKey(s),
          title: s,
          sub:
              [
                for (final p in all)
                  if (p.section == s) p.title,
              ].firstOrNull ??
              'Nobody yet',
          onTap: () => setState(() {
            _role = Role.student;
            _section = s;
          }),
          trailing: FaceStack(
            all.where((p) => p.section == s).take(3).toList(),
            more: all.where((p) => p.section == s).length - 3,
            edge: h.ground,
          ),
        ),
      CampusRow(
        leading: const GlyphDisc(Icons.meeting_room_rounded),
        title: 'Classes and rooms',
        sub: today == 0
            ? 'No classes today'
            : '${Fmt.plural(today, 'class', 'classes')} today. Move or cancel one.',
        rule: false,
        onTap: () => context.push(const ClassesPage()),
        trailing: Icon(Icons.chevron_right_rounded, color: h.inkSoft),
      ),
    ];
  }

  List<Widget> _group(BuildContext context, List<Person> all) {
    final group = [
      for (final p in all)
        if (p.role == _role && (_section == null || p.section == _section)) p,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return [
      SectionHead('${_section ?? groupOf(_role!)}, ${group.length}', key: _head),
      if (_role == Role.student) ...[
        ChoiceWrap<String?>(
          options: {null: 'All', for (final s in sections) s: s},
          isOn: (s) => s == _section,
          onTap: (s) => setState(() => _section = s),
          scroll: true,
        ),
        const SizedBox(height: 6),
      ],
      ..._rows(group),
    ];
  }

  Iterable<Widget> _rows(List<Person> people) => [
    for (final (i, p) in people.indexed)
      CampusRow(
        key: ValueKey(p.id),
        leading: FaceAvatar.of(p, asleep: !p.active),
        title: p.styled,
        sub: p.section == null
            ? p.title
            : '${p.section}, roll ${p.roll}${p.room == null ? '' : ', room ${p.room}'}',
        rule: i < people.length - 1,
        onTap: () => context.push(PersonPage(p.id)),
        trailing: p.active
            ? null
            : const Pill('Paused', icon: Icons.pause_rounded, tone: PillTone.warn),
      ),
  ];
}
