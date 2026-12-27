import '../../../../core/core.dart';
import '../../deeds.dart';
import '../events/poster.dart';
import '../map/place_now.dart';
import '../people/people_page.dart';
import '../people/person_sheet.dart';

const _hint = 'What do you need?';

/// Small words that say nothing about what somebody is looking for.
const _small = {
  'i',
  'im',
  'i’m',
  'my',
  'me',
  'we',
  'our',
  'is',
  'are',
  'am',
  'was',
  'be',
  'the',
  'a',
  'an',
  'to',
  'of',
  'in',
  'on',
  'at',
  'for',
  'and',
  'or',
  'it',
  'not',
  'no',
  'with',
  'from',
  'this',
  'that',
  'there', //
  'want',
  'need',
  'would',
  'like',
  'please',
  'can',
  'could',
  'do',
  'does',
  'did',
  'get',
  'have',
  'has',
  'where',
  'how',
  'when',
  'what',
  'who',
  'some',
  'something',
  'someone',
  'about',
};

/// What somebody typed without the small words, so that a whole sentence can
/// be asked: `my fan is broken` is about `fan` and `broken`. If there are only
/// small words, they all stay.
List<String> keywords(String typed) {
  final all = [
    for (final w in typed.toLowerCase().split(RegExp('[^a-z0-9’]+')))
      if (w.isNotEmpty) w,
  ];
  final strong = [
    for (final w in all)
      if (!_small.contains(w)) w,
  ];
  return strong.isEmpty ? all : strong;
}

/// The deeds that answer [asked], best first. Among equals, the title with the
/// fewest other words comes first. Small words do not count, so for `see` the
/// title `See what is on` has none.
List<Deed> answers(List<Deed> deeds, List<String> asked) {
  final out = <(int, int, int, Deed)>[];
  bool hits(String x, String w) => x.startsWith(w) || x.length > 3 && w.startsWith(x);
  for (final (i, d) in deeds.indexed) {
    final title = keywords(d.title), words = d.words.split(' ');
    var score = 0;
    for (final w in asked) {
      score += title.any((x) => hits(x, w)) ? 3 : (words.any((x) => hits(x, w)) ? 2 : 0);
    }
    final more = title.where((x) => !asked.any((w) => hits(x, w))).length;
    if (score > 0) out.add((-score, more, i, d));
  }
  out.sort(
    (a, b) => a.$1 != b.$1
        ? a.$1.compareTo(b.$1)
        : (a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3)),
  );
  return [for (final (_, _, _, d) in out) d];
}

/// Looks like a search field on the Campus tab, and opens the search page.
class SearchDoor extends StatelessWidget {
  const SearchDoor({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: () => Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: context.motion(const Duration(milliseconds: 260)),
          reverseTransitionDuration: context.motion(const Duration(milliseconds: 180)),
          pageBuilder: (_, _, _) => const SearchPage(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),
      label: 'Search the campus',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: ShapeDecoration(color: h.well, shape: Corners.soft(Corners.control)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: h.inkSoft),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    _hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body.size(16.5).tint(h.inkSoft),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One field for everything on campus. Results are grouped by what they are.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

/// Something that was found: how it reads and where it leads.
typedef _Hit = ({IconData icon, String title, String sub, AppLink link});

class _SearchPageState extends State<SearchPage> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _ask(String q) => setState(
    () => _field.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    ),
  );

  /// Everything that has each of the words [asked], in its name or in what is
  /// said about it. Names that start with them come first.
  static List<X> _best<X>(
    Iterable<X> all,
    List<String> asked,
    String Function(X) name, [
    String Function(X)? rest,
  ]) {
    final out = <(int, int, X)>[];
    next:
    for (final (i, x) in all.indexed) {
      final n = name(x).toLowerCase();
      var far = 0;
      for (final w in asked) {
        if (n.startsWith(w)) continue;
        if (n.contains(' $w')) {
          far += 1;
        } else if (n.contains(w)) {
          far += 2;
        } else if (rest != null && w.length > 2 && rest(x).toLowerCase().contains(w)) {
          far += 3;
        } else {
          continue next;
        }
      }
      out.add((far, i, x));
    }
    out.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    return [for (final (_, _, x) in out) x];
  }

  AppLink _desk(String kind, String place, Set<Role> own) =>
      own.contains(context.me.role) ? AppLink(kind) : AppLink(LinkKind.map, place);

  List<(String, List<_Hit>)> _things(List<String> asked) {
    final c = context.campus;
    final now = c.clock.now;
    return [
      (
        'Places',
        [
          for (final p in _best(University.places, asked, (p) => p.name, (p) => p.note))
            (
              icon: Icons.place_rounded,
              title: p.name,
              sub: placeNow(c, p).line,
              link: AppLink(LinkKind.map, p.id),
            ),
        ],
      ),
      (
        'Food',
        [
          for (final d in _best(
            c.canteen.menu,
            asked,
            (d) => d.name,
            (d) => '${d.note} ${d.section.label}',
          ))
            (
              icon: Icons.restaurant_rounded,
              title: d.name,
              sub: d.soldOut
                  ? 'Sold out today'
                  : '${Fmt.rupees(d.price)}, ready in ${d.minutes} min',
              link: _desk(LinkKind.order, 'canteen', const {Role.student, Role.cafeteria}),
            ),
        ],
      ),
      (
        'Books',
        [
          for (final b in _best(
            c.library.books,
            asked,
            (b) => b.title,
            (b) => '${b.author} ${b.about}',
          ))
            (
              icon: Icons.menu_book_rounded,
              title: b.title,
              sub:
                  '${b.author}. ${c.library.available(b.id) > 0 ? '${c.library.available(b.id)} on shelf ${b.shelf}' : 'All copies are out'}',
              link: _desk(LinkKind.loan, 'library', const {Role.student, Role.librarian}),
            ),
        ],
      ),
      (
        'What is on',
        [
          for (final e in _best(
            c.board.upcoming,
            asked,
            (e) => e.title,
            (e) => '${e.about} ${e.host} ${e.place}',
          ))
            (
              icon: Icons.local_activity_rounded,
              title: e.title,
              sub: '${Fmt.dayTime(e.start, now)}, ${e.place}',
              link: AppLink(LinkKind.event, e.id),
            ),
        ],
      ),
      (
        'Notices',
        [
          for (final n in _best(
            c.board.noticesFor(context.me),
            asked,
            (n) => n.title,
            (n) => n.body,
          ))
            (
              icon: Icons.push_pin_rounded,
              title: n.title,
              sub: '${c.people.byId(n.byId).first}, ${Fmt.ago(n.at, now)}',
              link: AppLink(LinkKind.notice, n.id),
            ),
        ],
      ),
      (
        'Lost and found',
        [
          for (final f in _best(
            c.board.found.where((f) => !f.returned),
            asked,
            (f) => f.what,
            (f) => f.note,
          ))
            (
              icon: Icons.umbrella_rounded,
              title: f.what,
              sub: 'Found at ${f.place}',
              link: AppLink(LinkKind.found, f.id),
            ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final asked = keywords(_field.text);
    final me = context.me;
    final deeds = [...?LinkScope.maybeOf(context)?.deeds, ...sharedDeeds(me.role)];
    final fitting = asked.isEmpty ? const <Deed>[] : answers(deeds, asked).take(4).toList();
    final people = asked.isEmpty
        ? const <Person>[]
        : _best(
            context.campus.people.all.where((p) => mayFind(me, p)),
            asked,
            (p) => p.name,
            (p) => p.title,
          );
    final groups = asked.isEmpty ? const <(String, List<_Hit>)>[] : _things(asked);
    final none = fitting.isEmpty && people.isEmpty && groups.every((g) => g.$2.isEmpty);
    return CampusPage(
      title: 'Search',
      children: [
        SearchField(
          hint: _hint,
          controller: _field,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        if (asked.isEmpty)
          _Ideas(deeds: deeds, onAsk: _ask)
        else if (none)
          const EmptyState(
            title: 'Nothing on campus matches',
            line: 'Check the spelling, or try one word of it.',
          )
        else ...[
          if (fitting.isNotEmpty) ...[
            const SectionHead('Things to do'),
            for (final (i, d) in fitting.indexed)
              Builder(
                key: ValueKey(d.title),
                builder: (row) => CampusRow(
                  leading: SizedBox(width: 34, child: Icon(d.icon, size: 24, color: h.bloomText)),
                  title: d.title,
                  trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
                  onTap: () => d.go(row),
                  rule: i < fitting.length - 1,
                ),
              ),
          ],
          if (people.isNotEmpty) ...[
            const SectionHead('People'),
            for (final (i, p) in people.take(4).indexed)
              PersonRow(p, key: ValueKey(p.id), rule: i < people.length - 1),
            if (people.length > 4)
              CampusRow(
                leading: SizedBox(
                  width: 46,
                  child: Icon(Icons.groups_rounded, size: 26, color: h.bloomText),
                ),
                title: '${people.length - 4} more people',
                trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
                onTap: () => context.push(PeoplePage(query: _field.text.trim())),
                rule: false,
              ),
          ],
          for (final (name, hits) in groups)
            if (hits.isNotEmpty) ...[
              SectionHead(name),
              for (final (i, hit) in hits.take(4).indexed)
                CampusRow(
                  key: ValueKey('$name ${hit.title}'),
                  leading: SizedBox(width: 34, child: Icon(hit.icon, size: 24, color: h.bloomText)),
                  title: hit.title,
                  sub: hit.sub,
                  onTap: () => context.openLink(hit.link),
                  rule: i < hits.length - 1 && i < 3,
                ),
            ],
        ],
      ],
    );
  }
}

/// Suggestions: things to do, and what people look for around this time of day.
class _Ideas extends StatelessWidget {
  const _Ideas({required this.deeds, required this.onAsk});
  final List<Deed> deeds;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final c = context.campus;
    final me = context.me;
    final event = c.board.upcoming.firstOrNull;
    final teacher = c.people.all
        .where((p) => p.role == Role.teacher && p.id != me.id && mayFind(me, p))
        .firstOrNull;
    final lost = c.board.found.where((f) => !f.returned).firstOrNull;
    final exams = c.board.noticesFor(me).any((n) => n.title.toLowerCase().contains('exams'));
    final dish =
        c.canteen.bestSellers.where((s) => !s.$1.soldOut).firstOrNull?.$1 ??
        c.canteen.menu.where((d) => !d.soldOut).firstOrNull;
    final book = c.library.books.where((b) => c.library.available(b.id) > 0).firstOrNull;
    final near = [
      for (final id in const ['canteen', 'library', 'clinic', 'bus']) University.place(id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Things to do'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in deeds.take(7))
              Builder(
                builder: (pill) =>
                    ChoicePill(d.title, icon: d.icon, on: false, onTap: () => d.go(pill)),
              ),
          ],
        ),
        const SectionHead('Right now'),
        for (final (i, p) in near.indexed)
          CampusRow(
            leading: SizedBox(
              width: 34,
              child: Icon(
                const {
                  'canteen': Icons.restaurant_rounded,
                  'library': Icons.local_library_rounded,
                  'clinic': Icons.medical_services_rounded,
                  'bus': Icons.directions_bus_rounded,
                }[p.id],
                size: 24,
                color: h.bloomText,
              ),
            ),
            title: placeNow(c, p).line,
            sub: p.name,
            onTap: () => context.openLink(AppLink(LinkKind.map, p.id)),
            rule: i < near.length - 1,
          ),
        const SectionHead('Try'),
        ChoiceWrap<String>(
          options: {
            for (final s in [
              ?teacher?.first,
              ?dish?.name,
              ?book?.title.split(' ').take(3).join(' '),
              if (event != null) mainTitle(event.title),
              ?lost?.what,
              if (exams) 'Exams',
            ])
              s: s,
          },
          isOn: (_) => false,
          onTap: onAsk,
        ),
      ],
    );
  }
}
