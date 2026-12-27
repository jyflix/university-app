import '../../../core/core.dart';
import 'refuse_sheet.dart';
import 'seal_table.dart';

/// One certificate on the registrar's desk, to be sealed or refused.
class SealPage extends StatelessWidget {
  const SealPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final papers = context.watch<PaperStore>();
    final r = papers.all.where((p) => p.id == id).firstOrNull;
    if (r == null) {
      return const GonePage(
        title: 'Paper',
        line: 'This request was taken back.',
        action: 'See the other papers',
        link: AppLink(LinkKind.paper),
      );
    }
    final now = context.watchNow();
    final who = context.campus.people.byId(r.studentId);
    final open = r.status == PaperStatus.asked, sealed = r.status == PaperStatus.sealed;
    final next = papers.pending.where((p) => p.id != r.id).firstOrNull;
    return SealTable(
      title: r.kind.label,
      above: open ? '${r.kind.label} for ${who.first}' : r.kind.label,
      line: open ? null : (sealed ? 'Sealed' : 'Not this time'),
      below: open
          ? r.why
          : (sealed
                ? 'In ${who.first}’s papers since ${Fmt.dayTimeIn(r.decidedAt!, now)}.'
                : '${who.first} was told ${Fmt.dayTimeIn(r.decidedAt!, now)}.'),
      paper: (seal) => PaperSlip(r, lift: 1.4, seal: seal),
      spot: (right: 25, bottom: 25, size: 112),
      open: open,
      sealed: sealed,
      onSeal: () => papers.decide(id, seal: true),
      refuse: 'Not this time',
      onRefuse: () => showRefuse(context, r),
      after: next == null
          ? CampusButton('Back', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
          : CampusButton(
              'Next, ${Fmt.inside(next.kind.label)} for ${context.campus.people.byId(next.studentId).first}',
              onTap: () => context.goOn(AppLink(LinkKind.paper, next.id), SealPage(next.id)),
            ),
      children: [
        if (r.studentId == Cast.student && !open) ...[
          const SizedBox(height: 18),
          Handoff(
            to: Role.student,
            doing: sealed ? 'to pick it up' : 'to ask again',
            link: AppLink(LinkKind.paper, r.id),
          ),
        ],
        _FileCheck(who, r),
      ],
    );
  }
}

/// What the registrar looks up about [who] before sealing the certificate.
class _FileCheck extends StatelessWidget {
  const _FileCheck(this.who, this.request);
  final Person who;
  final PaperRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, now = context.watchNow();
    final late = context.watch<FinanceStore>().of(who.id).where((i) => i.overdue(now)).length;
    final books = context
        .watch<LibraryStore>()
        .openLoansOf(who.id)
        .where((l) => l.daysLate(now) > 0)
        .length;
    final rate = c.attendance.tallies(who.id).isEmpty ? null : c.attendance.overall(who.id);
    final fine = rate == null || rate >= University.attendanceBar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('In the file'),
        CampusRow(
          leading: FaceAvatar.of(who),
          title: who.name,
          sub:
              '${who.title}${who.section == null ? '' : ', ${who.section}'}. Asked ${Fmt.ago(request.at, now)}.',
          onTap: () => context.showPerson(who),
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
        ),
        SealCheck(who.active, who.active ? 'On the roll, card ${who.cardNo}' : 'Access is paused'),
        SealCheck(
          late == 0,
          late == 0 ? 'No bill is late' : '${Fmt.plural(late, 'bill')} past the day',
        ),
        SealCheck(
          books == 0,
          books == 0 ? 'No library book is late' : '${Fmt.plural(books, 'library book')} late',
        ),
        if (rate != null) SealCheck(fine, 'Came to ${Fmt.percent(rate)} of classes'),
      ],
    );
  }
}
