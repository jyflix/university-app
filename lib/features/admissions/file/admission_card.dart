import '../../../core/core.dart';
import '../words.dart';

/// The number that makes an applicant a student, fresh from the printer. Below
/// it, whoever has them next.
class AdmissionCard extends StatelessWidget {
  const AdmissionCard(this.a, {super.key, required this.fresh});
  final Applicant a;

  /// It has just been given, so the card is printed while you watch.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final programme = campus.admissions.programme(a.programmeId);
    final student = campus.people.find(a.studentId);
    final bill = student == null ? null : context.watch<FinanceStore>().dueFor(student.id).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Admission'),
      _printed(
        Slip(
          paper: Paper.white,
          top: SlipEdge.zigzag,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Admission number', style: T.tiny.tint(Hues.slipInkSoft)),
            const SizedBox(height: 4),
            FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(a.admissionNo ?? '', style: T.figureLarge.size(38).tint(Hues.slipInk))),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: SlipField('Name', a.name)),
              const SizedBox(width: 16),
              Expanded(child: SlipField('Programme', programme.name)),
            ]),
            const SizedBox(height: 16),
            BarStrip(a.admissionNo ?? a.id),
          ]),
        ),
      ),
      if (student != null) ...[
        const SizedBox(height: 16),
        CampusRow(
          leading: FaceAvatar.of(student),
          title: '${a.first} is on campus now',
          sub: 'Their page, number and messages',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          rule: bill != null,
          onTap: () => context.showPerson(student),
        ),
      ],
      if (bill != null) ...[
        const SizedBox(height: 16),
        Handoff(to: Role.accounts, doing: 'to take the admission fee', link: AppLink(LinkKind.invoice, bill.id)),
      ],
    ]);
  }

  /// The printer runs once. Later the card is simply there.
  Widget _printed(Widget card) => fresh ? PrintOut(child: card) : card;
}
