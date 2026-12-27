import '../../../core/core.dart';

/// The printed part every outpass has: who, where, and when.
class PassFields extends StatelessWidget {
  const PassFields(this.pass, {super.key});
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final now = context.watchNow();
    // The pm never stands on a line of its own.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlipHead(
          title: 'Outpass',
          number: pass.code,
          issuer: '${University.hostel}, ${University.town}',
        ),
        const SizedBox(height: 14),
        SlipField('Name and room', '${who.name}, ${who.room ?? 'day scholar'}', strong: true),
        const SizedBox(height: 8),
        SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now))),
            const SizedBox(width: 18),
            Expanded(child: SlipField('Back by', Fmt.dayTime(pass.backBy, now))),
          ],
        ),
      ],
    );
  }
}
