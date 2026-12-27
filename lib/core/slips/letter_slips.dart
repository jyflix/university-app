import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/health.dart';
import '../campus/leave.dart';
import '../campus/papers.dart';
import '../campus/people.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import '../props/gold_seal.dart';
import 'signature.dart';
import 'slip.dart';
import 'stamps.dart';

/// The mint note a doctor writes after a visit.
class RestSlip extends StatelessWidget {
  const RestSlip(this.visit, {super.key, this.lift = 1, this.signed = true});
  final Visit visit;
  final double lift;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(visit.personId);
    final doctor = context.campus.people.persona(Role.health);
    return Slip(
      paper: Paper.mint,
      lift: lift,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SlipHead(title: 'Medical note', number: 'No. ${visit.token}', issuer: University.clinic),
          const SizedBox(height: 12),
          SlipField('For', '${who.name}, ${Fmt.date(visit.seenAt ?? visit.at)}', strong: true),
          const SizedBox(height: 8),
          SlipField('Came in with', visit.reason),
          if (visit.note != null) ...[
            const SizedBox(height: 8),
            SlipField('Advice', visit.note!, maxLines: 5),
          ],
          if (visit.medicines.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Medicines', style: T.tiny.tint(Hues.slipInkSoft)),
            for (final MapEntry(key: name, value: how) in visit.medicines.entries)
              Text.rich(
                TextSpan(
                  text: name,
                  children: [
                    if (how.isNotEmpty)
                      TextSpan(
                        text: '  $how',
                        style: const TextStyle(fontVariations: [FontVariation('wght', 460)]),
                      ),
                  ],
                ),
                style: T.body.weight(640),
              ),
          ],
          if (visit.restDays > 0) ...[
            const SizedBox(height: 10),
            Text('Rest for ${Fmt.plural(visit.restDays, 'day')}', style: T.heading),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              children: [
                Signature(doctor.name, signed: signed),
                Text(doctor.styled, style: T.tiny.tint(Hues.slipInkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A request for leave from somebody on the staff. The registrar stamps it.
class LeaveSlip extends StatelessWidget {
  const LeaveSlip(this.leave, {super.key, this.lift = 1});
  final Leave leave;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(leave.personId);
    final l = leave;
    return Stamped(
      down: l.status != LeaveStatus.pending,
      corner: l.status == LeaveStatus.declined ? const Offset(16, 40) : const Offset(18, 16),
      stamp: l.status == LeaveStatus.declined
          ? const RubberStamp('DECLINED', color: Hues.stampRed, size: 21)
          : RubberStamp.round(
              'GRANTED',
              rim: 'OFFICE OF THE REGISTRAR',
              sub: l.decidedAt == null ? null : Fmt.dayMonth(l.decidedAt!).toUpperCase(),
              size: 96,
            ),
      child: Slip(
        paper: Paper.buff,
        lift: lift,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SlipHead(
              title: 'Leave request',
              number: Fmt.plural(l.days, 'day'),
              issuer: 'Office of the Registrar',
            ),
            const SizedBox(height: 12),
            SlipField('Name', who.styled, strong: true),
            const SizedBox(height: 8),
            SlipField(
              'Dates',
              l.days == 1 ? Fmt.date(l.from) : '${Fmt.date(l.from)} to ${Fmt.date(l.to)}',
            ),
            const SizedBox(height: 8),
            SlipField('Reason', l.reason, maxLines: 3),
            if (l.declineReason != null) ...[
              const SizedBox(height: 8),
              Text('“${l.declineReason}”', style: T.body.weight(560).tint(Hues.stampRed)),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: SlipField(
                    who.role == Role.teacher ? 'Classes taken by' : 'Work covered by',
                    people.find(l.coverId)?.styled ??
                        (who.role == Role.teacher ? 'The office decides' : 'Nobody needed'),
                  ),
                ),
                const SizedBox(width: 16),
                StampSpot('Registrar’s seal', size: 96, used: l.status != LeaveStatus.pending),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A paper from the registrar, such as a certificate or a transcript. It gets a
/// signature and a gold seal once the registrar has sealed it.
class PaperSlip extends StatelessWidget {
  const PaperSlip(this.request, {super.key, this.lift = 1, this.tilt, this.seal});
  final PaperRequest request;
  final double lift;

  /// How the phone is tilted. The light on the gold seal moves with it.
  final ValueListenable<Offset>? tilt;

  /// The key of the gold seal, for a page that has to find it.
  final Key? seal;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final people = context.campus.people;
    final who = people.byId(r.studentId);
    final registrar = people.persona(Role.admin);
    final sealed = r.status == PaperStatus.sealed;
    final body = switch (r.kind) {
      PaperKind.bonafide =>
        'This is to certify that ${who.name}, card ${who.cardNo}, is a student of this university in the ${who.title} programme.',
      PaperKind.transcript =>
        'This is a true record of the grades earned by ${who.name}, card ${who.cardNo}, in every semester completed so far.',
      PaperKind.idCard when sealed =>
        '${who.name} has a new campus card, number ${who.cardNo}. The old one has stopped working.',
      PaperKind.idCard =>
        'Issue a new campus card to ${who.name}. The old card ${who.cardNo} stops working when this is sealed.',
      PaperKind.nameChange when sealed && r.corrected != null =>
        'The name on record for card ${who.cardNo} is ${r.corrected!.$1} from now on, as on the ${r.corrected!.$2}.',
      PaperKind.nameChange => 'Correct the name on record for card ${who.cardNo}. ${r.why}',
    };
    final paper = Stamped(
      down: r.status == PaperStatus.refused,
      corner: const Offset(26, 58),
      stamp: const RubberStamp('DECLINED', color: Hues.stampRed, size: 22),
      child: Slip(
        paper: Paper.white,
        lift: lift,
        padding: const EdgeInsets.all(9),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Hues.stampInk.withValues(alpha: .5), width: 1.4),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              children: [
                Text(
                  University.name,
                  textAlign: TextAlign.center,
                  style: T.heading.width(112).weight(760),
                ),
                Text(
                  '${University.town}, since ${University.founded}',
                  style: T.tiny.tint(Hues.slipInkSoft),
                ),
                const SizedBox(height: 16),
                Text(r.kind.label, textAlign: TextAlign.center, style: T.title.size(23)),
                const SizedBox(height: 10),
                Text(body, textAlign: TextAlign.center, style: T.body),
                if (r.declineReason != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    '“${r.declineReason}”',
                    textAlign: TextAlign.center,
                    style: T.body.weight(560).tint(Hues.stampRed),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Signature(registrar.name, signed: sealed, size: const Size(118, 38)),
                            Text('Registrar', style: T.tiny.tint(Hues.slipInkSoft)),
                            const SizedBox(height: 8),
                            Text(r.serial, style: T.figureSmall.tint(Hues.stampRed)),
                          ],
                        ),
                      ),
                    ),
                    StampSpot('Seal', size: 112, used: r.status != PaperStatus.asked),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        paper,
        if (sealed)
          Positioned(
            right: 22,
            bottom: 24,
            child: GoldSeal(key: seal, tilt: tilt),
          ),
      ],
    );
  }
}
