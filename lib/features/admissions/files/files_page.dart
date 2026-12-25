import '../../../core/core.dart';
import '../counter/enquiry_form.dart';
import '../file/file_page.dart';
import '../words.dart';
import 'drawer.dart';

/// The filing drawer: every applicant as a buff folder. What is stuck stands
/// in front, what is done stands at the back.
class FilesPage extends StatefulWidget {
  const FilesPage({super.key, this.programmeId, this.stuck = false});

  /// Opens with only this programme.
  final String? programmeId;

  /// Opens with only the files that cannot move on.
  final bool stuck;

  @override
  State<FilesPage> createState() => _FilesPageState();
}

/// A part of the drawer, behind its own divider.
enum _Part {
  stuck('Something is missing'),
  talks('An interview is planned'),
  seal('The offer waits for its seal'),
  ready('Ready for the next step'),
  done('In flower'),
  gone('Withdrawn');

  const _Part(this.title);
  final String title;

  static _Part of(Applicant a, DateTime now) => switch (a) {
        Applicant(withdrawn: true) => gone,
        Applicant(stage: Stage.enrolled) => done,
        _ when a.need != null => stuck,
        _ when a.talksLater(now) => talks,
        _ when a.atRegistrar => seal,
        _ => ready,
      };
}

class _FilesPageState extends State<FilesPage> {
  final _query = TextEditingController();
  Stage? _stage;
  late bool _stuck = widget.stuck;
  late String? _programme = widget.programmeId;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _fits(Applicant a) {
    final q = _query.text.trim().toLowerCase();
    return (_stage == null || (a.stage == _stage && !a.withdrawn)) &&
        (!_stuck || (a.need != null && !a.withdrawn)) &&
        (_programme == null || a.programmeId == _programme) &&
        (q.isEmpty || a.name.toLowerCase().contains(q) || a.city.toLowerCase().contains(q) || a.phone.replaceAll(' ', '').contains(q.replaceAll(' ', '')) || a.fileNo.toLowerCase().contains(q));
  }

  /// Closest to an offer first: those are the ones worth a call. Among equals,
  /// whoever has waited longest.
  static int _order(Applicant a, Applicant b) => a.stage != b.stage ? b.stage.index - a.stage.index : a.since.compareTo(b.since);

  void _clear() => setState(() {
        _query.clear();
        _stage = null;
        _stuck = false;
        _programme = null;
      });

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final store = context.watch<AdmissionStore>();
    final open = store.all.where((a) => !a.withdrawn && a.stage != Stage.enrolled).length;
    final now = context.watchNow();
    final stuck = store.all.where((a) => _Part.of(a, now) == _Part.stuck).length;
    final found = store.all.where(_fits).toList();
    final parts = {for (final p in _Part.values) p: [for (final a in found) if (_Part.of(a, now) == p) a]..sort(_order)}..removeWhere((_, files) => files.isEmpty);
    return CampusPage(
      title: 'Files',
      lead: stuck == 0 ? 'All $open open files can move on.' : '$stuck of $open open files are waiting for something.',
      actions: [Builder(builder: (context) => RoundButton(Icons.add_rounded, label: 'New enquiry', onTap: () => context.pushPaper(const EnquiryForm(), paper: Paper.buff)))],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 10, Gap.page, 0),
          sliver: SliverList.list(children: [
            SearchField(hint: 'Name, city or phone', controller: _query, onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            ChoiceWrap<Stage?>(
              scroll: true,
              options: {null: 'Stuck', for (final s in Stage.values) s: s.many},
              icons: const {null: Icons.push_pin_rounded},
              isOn: (s) => s == null ? _stuck : s == _stage,
              onTap: (s) => setState(() {
                if (s == null) {
                  _stuck = !_stuck;
                } else {
                  _stage = s == _stage ? null : s;
                }
              }),
            ),
            const SizedBox(height: 8),
            ChoiceWrap<String>(
              scroll: true,
              options: {for (final p in AdmissionStore.programmes) p.id: p.short},
              isOn: (id) => id == _programme,
              onTap: (id) => setState(() => _programme = id == _programme ? null : id),
            ),
          ]),
        ),
        if (parts.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              child: EmptyState(title: 'No such file', line: 'Nobody in the drawer matches all of that.', action: 'Show all files', onAction: _clear),
            ),
          ),
        for (final MapEntry(key: part, value: files) in parts.entries) ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            sliver: SliverToBoxAdapter(child: SectionHead(part.title, trailing: Text('${files.length}', style: T.figureSmall.tint(h.inkSoft)))),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            sliver: SliverList.builder(
              itemCount: files.length,
              itemBuilder: (context, i) => DrawerFolder(
                files[i],
                key: ValueKey(files[i].id),
                place: i,
                last: i == files.length - 1,
                onTap: (folder) => folder.pushPaper(FilePage(files[i].id), paper: Paper.buff),
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}
