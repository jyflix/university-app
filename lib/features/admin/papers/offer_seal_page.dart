import '../../../core/core.dart';
import '../applicants/applicant_page.dart';
import 'seal_table.dart';

/// An offer of a place, already signed by the admissions desk. It goes out once
/// the registrar has sealed it.
class OfferSealPage extends StatelessWidget {
  const OfferSealPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final a = store.all.where((a) => a.id == id).firstOrNull;
    final sealed = a != null && a.stage.index >= Stage.offered.index,
        open = a != null && a.atRegistrar;
    if (a == null || a.withdrawn) {
      return const GonePage(
        title: 'Offer',
        line: 'They no longer want the place.',
        action: 'See all files',
        link: AppLink(LinkKind.applicant),
      );
    }
    final now = context.watchNow();
    final first = a.name.split(' ').first, desk = context.campus.people.persona(Role.admissions);
    final p = store.programme(a.programmeId),
        left = store.left(p.id),
        out = store.at(Stage.offered).where((o) => o.programmeId == p.id && o.id != a.id).length;
    final next = store.toSeal.where((o) => o.id != a.id).firstOrNull;
    return SealTable(
      title: 'Offer',
      above: open ? 'An offer for $first' : 'Offer',
      line: open ? null : (sealed ? 'Sealed' : 'Back at the desk'),
      below: open
          ? '${desk.first} signed it ${Fmt.dayTimeIn(a.signedAt!, now)}.'
          : (sealed ? '$first has it now.' : '${desk.first} has it again.'),
      paper: (seal) =>
          OfferLetter(a, signed: open || sealed, sealed: sealed, seal: seal, falls: false),
      spot: (right: 22, bottom: 30, size: 92),
      open: open,
      sealed: sealed,
      onSeal: () => store.sealOffer(id),
      refuse: 'Send it back',
      onRefuse: () => _ask(context, a),
      after: next == null
          ? CampusButton('Back', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
          : CampusButton(
              'Next, the offer for ${next.name.split(' ').first}',
              onTap: () =>
                  context.goOn(AppLink(LinkKind.applicant, next.id), OfferSealPage(next.id)),
            ),
      children: [
        if (!open) ...[
          const SizedBox(height: 18),
          Handoff(
            to: Role.admissions,
            doing: sealed ? 'to enrol them when they say yes' : 'to look at it again',
            link: AppLink(LinkKind.applicant, a.id),
          ),
        ],
        const SectionHead('In the file'),
        CampusRow(
          leading: FaceAvatar(a.face, seed: stableHash(a.id)),
          title: a.name,
          sub: '${p.name}, from ${a.city}',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          rule: false,
          onTap: () => context.push(ApplicantPage(a.id)),
        ),
        SealCheck(
          a.papersComplete,
          a.papersComplete
              ? 'All ${a.papers.length} papers are in'
              : '${a.papersIn} of ${a.papers.length} papers are in',
        ),
        if (a.interviewAt case final at?)
          SealCheck(!at.isAfter(now), 'Interviewed ${Fmt.dayIn(at, now)}'),
        SealCheck(a.score >= 60, 'Entrance score ${a.score} of 100'),
        SealCheck(
          left > out,
          '${Fmt.plural(left, 'seat')} left in ${p.short}, ${out == 0 ? 'no other offer' : Fmt.plural(out, 'other offer')} out',
        ),
        if (a.notes.isNotEmpty) const SectionHead('Notes'),
        for (final (i, n) in a.notes.take(3).indexed)
          CampusRow(title: n.text, sub: Fmt.day(n.at, now), rule: i < a.notes.length - 1 && i < 2),
      ],
    );
  }

  Future<void> _ask(BuildContext context, Applicant a) async {
    final desk = context.campus.people.persona(Role.admissions).first;
    final why = await askWhy(
      context,
      title: 'What is missing?',
      lead: '$desk reads it in the file, and signs again when it is settled.',
      usual: const [
        'How did the interview go?',
        'The score is low, tell me why',
        'We have more offers out than seats',
        'A paper does not look right',
      ],
    );
    if (why == null || !context.mounted) return;
    context.campus.admissions.returnOffer(a.id, why);
    Buzz.tap(context);
    say(context, '$desk has it back', icon: Icons.reply_rounded);
  }
}
