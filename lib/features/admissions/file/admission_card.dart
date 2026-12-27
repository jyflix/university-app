import '../../../core/core.dart';
import '../../shared/applicants/words.dart';

/// The card with the admission number that makes an applicant a student. Below
/// it are the links to their page, to the warden for a bed, and to accounts for
/// the admission fee.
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
    final bill = student == null
        ? null
        : context.watch<FinanceStore>().dueFor(student.id).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Admission'),
        _printed(
          Slip(
            paper: Paper.white,
            top: SlipEdge.zigzag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Admission number', style: T.tiny.tint(Hues.slipInkSoft)),
                const SizedBox(height: 4),
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    a.admissionNo ?? '',
                    style: T.figureLarge.size(38).tint(Hues.slipInk),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: SlipField('Name', a.name)),
                    const SizedBox(width: 16),
                    Expanded(child: SlipField('Programme', programme.name)),
                  ],
                ),
                const SizedBox(height: 16),
                BarStrip(a.admissionNo ?? a.id),
              ],
            ),
          ),
        ),
        if (student != null) ...[
          const SizedBox(height: 16),
          CampusRow(
            leading: FaceAvatar.of(student),
            title: '${a.first} is on campus now',
            sub: 'Their page, number and messages',
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => context.showPerson(student),
          ),
          _Bed(student, short: programme.short),
        ],
        if (bill != null) ...[
          const SizedBox(height: 16),
          Handoff(
            to: Role.accounts,
            doing: 'to take the admission fee',
            link: AppLink(LinkKind.invoice, bill.id),
          ),
        ],
      ],
    );
  }

  /// The printer runs once. Later the card is simply there.
  Widget _printed(Widget card) => fresh ? PrintOut(child: card) : card;
}

/// The row about a room in the hostel: where the student lives, or a button to
/// ask the warden for a bed.
class _Bed extends StatelessWidget {
  const _Bed(this.student, {required this.short});
  final Person student;
  final String short;

  @override
  Widget build(BuildContext context) {
    final hostel = context.watch<HostelStore>(),
        warden = context.campus.people.persona(Role.warden).first;
    final b = hostel.bedOf(student.id);
    return CampusRow(
      leading: SizedBox(
        width: 44,
        height: 44,
        child: Icon(Icons.bed_rounded, size: 25, color: context.hues.ink),
      ),
      title: switch (b?.status) {
        BedStatus.given => 'Room ${student.room} in ${University.hostel}',
        BedStatus.declined => 'No bed this time',
        BedStatus.asked => '$warden looks for a bed',
        _ => 'Do they need a bed?',
      },
      sub: switch (b?.status) {
        BedStatus.given => HostelStore.floorOf(student.room!),
        BedStatus.declined => b!.reason,
        BedStatus.asked => 'Asked ${Fmt.ago(b!.at, context.watchNow())}',
        _ => '$warden gives out the rooms',
      },
      trailing: b == null
          ? CampusButton(
              'Ask $warden',
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: () {
                Buzz.tap(context);
                hostel.askForBed(student.id, why: 'New in $short');
              },
            )
          : Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
      onTap: b == null ? null : () => context.openLink(AppLink(LinkKind.bed, b.id)),
      rule: false,
    );
  }
}
