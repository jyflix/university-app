import '../../../core/core.dart';
import '../../shared/applicants/plant_picture.dart';

/// Everybody who wants to join, by how far they have grown. The registrar
/// reads the files; the admissions counter moves them.
class FilesPage extends StatefulWidget {
  const FilesPage({super.key, this.stage});

  /// The stage that is chosen at first, or null for all of them.
  final Stage? stage;

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  late Stage? _stage = widget.stage;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final found =
        [
          for (final a in store.all)
            if (!a.withdrawn &&
                (_stage == null || a.stage == _stage) &&
                finds(_query, '${a.name} ${a.city} ${store.programme(a.programmeId).name}'))
              a,
        ]..sort(
          (a, b) => a.stage == b.stage ? b.since.compareTo(a.since) : b.stage.index - a.stage.index,
        );
    return CampusPage(
      title: 'Applicants',
      lead: 'Read only. The admissions counter moves the files.',
      children: [
        const SizedBox(height: 6),
        SearchField(hint: 'Name, city or programme', onChanged: (q) => setState(() => _query = q)),
        const SizedBox(height: 12),
        ChoiceWrap<Stage?>(
          options: {null: 'All', for (final s in Stage.values) s: '${s.label} ${store.count(s)}'},
          isOn: (s) => s == _stage,
          onTap: (s) => setState(() => _stage = s),
          scroll: true,
        ),
        const SizedBox(height: 8),
        if (found.isEmpty)
          const EmptyState(
            title: 'No file like that',
            line: 'Try another stage or a shorter name.',
            compact: true,
          ),
        for (final (i, a) in found.indexed)
          CampusRow(
            key: ValueKey(a.id),
            leading: FaceAvatar(a.face, seed: stableHash(a.id)),
            title: a.name,
            sub: '${store.programme(a.programmeId).short}, from ${a.city}',
            rule: i < found.length - 1,
            trailing: Semantics(label: a.stage.label, child: PlantThumb(a)),
            onTap: () => context.openLink(AppLink(LinkKind.applicant, a.id)),
          ),
      ],
    );
  }
}
