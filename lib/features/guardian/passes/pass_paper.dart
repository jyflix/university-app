import '../../../core/core.dart';
import 'pen_ink.dart';

/// The printed part every outpass has: who, where, and when.
class PassFields extends StatelessWidget {
  const PassFields(this.pass, {super.key});
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final now = context.watchNow();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SlipHead(title: 'Outpass', number: pass.code, issuer: '${University.hostel}, ${University.town}'),
      const SizedBox(height: 14),
      SlipField('Name and room', '${who.name}, ${who.room ?? 'day scholar'}', strong: true),
      const SizedBox(height: 8),
      SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now))),
        const SizedBox(width: 18),
        Expanded(child: SlipField('Back by', Fmt.dayTime(pass.backBy, now))),
      ]),
    ]);
  }
}

/// A pass signed by hand on this phone, with the signature as it was written.
class SignedPass extends StatelessWidget {
  const SignedPass(this.pass, {super.key, required this.ink});
  final Outpass pass;
  final PenInk ink;

  /// The slip as this phone knows it: with your own ink if you signed here.
  static Widget of(Outpass pass) => switch (PenInk.onSlip[pass.id]) {
        final ink? when pass.consentAt != null => SignedPass(pass, ink: ink),
        _ => OutpassSlip(pass),
      };

  @override
  Widget build(BuildContext context) {
    final declined = pass.status == PassStatus.declined;
    final stamped = pass.approvedAt != null || declined;
    final through = context.hues.ground;
    return Slip(
      paper: Paper.canary,
      padding: EdgeInsets.zero,
      child: Stamped(
        down: stamped,
        stamp: declined
            ? const RubberStamp('DECLINED', color: Hues.stampRed, size: 21)
            : RubberStamp.round('APPROVED', rim: 'GULMOHAR UNIVERSITY HOSTELS', sub: Fmt.dayMonth(pass.approvedAt ?? context.campus.clock.now).toUpperCase(), size: 104),
        corner: declined ? const Offset(14, 108) : const Offset(16, 76),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PassFields(pass),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(label: 'Signed by you', child: InkMark(ink)),
                  const SizedBox(width: 136, child: DottedRule()),
                  const SizedBox(height: 3),
                  Text('Guardian', style: T.tiny.tint(Hues.slipInkSoft)),
                ]),
              ),
              StampSpot('Warden’s stamp', size: 104, used: stamped),
            ]),
            if (pass.declineReason != null) ...[const SizedBox(height: 10), Text('“${pass.declineReason}”', style: T.body.weight(560).tint(Hues.stampRed))],
            const SizedBox(height: 14),
            const DottedRule(),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Punch(label: 'Out', time: pass.outAt == null ? null : Fmt.time(pass.outAt!), through: through)),
              Expanded(child: Punch(label: 'In', time: pass.inAt == null ? null : Fmt.time(pass.inAt!), through: through)),
            ]),
          ]),
        ),
      ),
    );
  }
}
