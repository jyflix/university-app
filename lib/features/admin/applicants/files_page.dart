import '../../../core/core.dart';
import 'applicant_page.dart';
import 'pot.dart';

/// Everybody who wants to join, by how far they have grown. The registrar
/// reads the files; the admissions counter moves them.
class FilesPage extends StatefulWidget {
  const FilesPage({super.key, this.stage});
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
    final found = [
      for (final a in store.all)
        if (!a.withdrawn && (_stage == null || a.stage == _stage) && (_query.isEmpty || '${a.name} ${a.city} ${store.programme(a.programmeId).name}'.toLowerCase().contains(_query))) a,
    ]..sort((a, b) => a.stage == b.stage ? b.since.compareTo(a.since) : b.stage.index - a.stage.index);
    return CampusPage(title: 'Applicants', lead: 'Read only. The admissions counter moves the files.', slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(Gap.page, 6, Gap.page, 8),
        sliver: SliverList.list(children: [
          SearchField(hint: 'Name, city or programme', onChanged: (q) => setState(() => _query = q.trim().toLowerCase())),
          const SizedBox(height: 12),
          ChoiceWrap<Stage?>(options: {null: 'All', for (final s in Stage.values) s: '${s.label} ${store.count(s)}'}, isOn: (s) => s == _stage, onTap: (s) => setState(() => _stage = s), scroll: true),
        ]),
      ),
      if (found.isEmpty)
        const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(Gap.page), child: EmptyState(title: 'No file like that', line: 'Try another stage or a shorter name.', compact: true)))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, 40),
          sliver: SliverList.builder(
            itemCount: found.length,
            itemBuilder: (context, i) {
              final a = found[i];
              return CampusRow(
                leading: FaceAvatar(a.face, seed: stableHash(a.id)),
                title: a.name,
                sub: '${store.programme(a.programmeId).short}, from ${a.city}',
                rule: i < found.length - 1,
                trailing: PotPicture(a.stage),
                onTap: () => context.push(ApplicantPage(a.id)),
              );
            },
          ),
        ),
    ]);
  }
}

/// A small pot at the end of a row.
class PotPicture extends StatelessWidget {
  const PotPicture(this.stage, {super.key});
  final Stage stage;

  @override
  Widget build(BuildContext context) => Semantics(
        label: stage.label,
        child: CustomPaint(size: const Size(40, 52), painter: _PotPainter(stage, context.hues.dark)),
      );
}

class _PotPainter extends CustomPainter {
  _PotPainter(this.stage, this.dark);
  final Stage stage;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) => paintPot(canvas, Offset(size.width / 2, size.height - 2), 22, stage, on: IndoorLight(night: dark).on);

  @override
  bool shouldRepaint(_PotPainter old) => old.stage != stage || old.dark != dark;
}
