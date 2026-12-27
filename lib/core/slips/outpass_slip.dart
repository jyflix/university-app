import 'package:material_ui/material_ui.dart';

import '../campus/outpass.dart';
import '../campus/people.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'ink.dart';
import 'punch.dart';
import 'signature.dart';
import 'slip.dart';
import 'stamps.dart';

/// The yellow outpass, which lets a hostel resident leave the campus. The
/// guardian signs it, the warden stamps it and the guard punches it at the gate.
class OutpassSlip extends StatelessWidget {
  const OutpassSlip(this.pass, {super.key, this.compact = false, this.lift = 1, this.through});
  final Outpass pass;

  /// Only the heading, the trip and its state, for lists.
  final bool compact;
  final double lift;

  /// The colour seen through the punched holes. When null, it is the background
  /// of the page.
  final Color? through;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final guardian = context.campus.people.find(who.guardianId)?.name ?? 'Guardian';
    final now = context.watchNow();
    final late = pass.lateAt(now);
    final mark = pass.stamp;
    final stamp = switch (pass.status) {
      PassStatus.declined => const RubberStamp('DECLINED', color: Hues.stampRed, size: 21),
      _ => RubberStamp.round(
        'APPROVED',
        rim: 'GULMOHAR UNIVERSITY HOSTELS',
        sub: Fmt.dayMonth(pass.approvedAt ?? now).toUpperCase(),
        size: 104,
        angle: mark?.turn ?? -.2,
      ),
    };
    if (compact) {
      return Slip(
        paper: Paper.canary,
        lift: lift,
        bottom: SlipEdge.cut,
        padding: Slip.small,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Outpass', style: T.heading.width(88).weight(760))),
                Text(pass.code, style: T.figureSmall.tint(Hues.stampRed).size(16)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${who.first} to ${pass.destination}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.lead,
            ),
            const SizedBox(height: 2),
            Text(
              outpassLine(pass, now),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.small.weight(560).tint(late ? Hues.stampRed : Hues.slipInkSoft),
            ),
          ],
        ),
      );
    }
    final paper = Slip(
      paper: Paper.canary,
      lift: lift,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stamped(
            down: pass.approvedAt != null || pass.status == PassStatus.declined,
            newest: pass.outAt == null && pass.status != PassStatus.cancelled,
            stamp: stamp,
            corner: pass.status == PassStatus.declined
                ? const Offset(14, 44)
                : const Offset(16, 12),
            spot: mark == null || pass.status == PassStatus.declined
                ? null
                : Offset(mark.x, mark.y),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SlipHead(
                    title: 'Outpass',
                    number: pass.code,
                    issuer: '${University.hostel}, ${University.town}',
                  ),
                  const SizedBox(height: 14),
                  SlipField(
                    'Name and room',
                    '${who.name}, ${who.room ?? 'day scholar'}',
                    strong: true,
                  ),
                  const SizedBox(height: 8),
                  SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now), fit: true),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: SlipField('Back by', Fmt.dayTime(pass.backBy, now), fit: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (pass.ink case final ink? when pass.consentAt != null)
                              Semantics(label: 'Signed by $guardian', child: InkMark(ink))
                            else
                              Signature(guardian, signed: pass.consentAt != null),
                            const SizedBox(width: 136, child: DottedRule()),
                            const SizedBox(height: 3),
                            Text('Guardian', style: T.tiny.tint(Hues.slipInkSoft)),
                          ],
                        ),
                      ),
                      StampSpot(
                        'Warden’s stamp',
                        size: 104,
                        used:
                            pass.approvedAt != null ||
                            pass.status == PassStatus.declined ||
                            pass.status == PassStatus.cancelled,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // The reason stands below the stamp, which would cover a long one.
          if (pass.declineReason != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: Text('“${pass.declineReason}”', style: T.body.weight(560).tint(Hues.stampRed)),
            ),
          const _Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Row(
              children: [
                Expanded(
                  child: Punch(
                    label: 'Out',
                    time: pass.outAt == null ? null : Fmt.time(pass.outAt!),
                    newest: pass.inAt == null,
                    through: through ?? context.hues.ground,
                  ),
                ),
                Expanded(
                  child: Punch(
                    label: 'In',
                    time: pass.inAt == null ? null : Fmt.time(pass.inAt!),
                    through: through ?? context.hues.ground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Stamped(
      down: pass.status == PassStatus.cancelled,
      at: const Alignment(.76, .36),
      stamp: const RubberStamp('TAKEN BACK', color: Hues.stampRed, size: 25),
      child: paper,
    );
  }
}

/// One line on where a pass stands.
String outpassLine(Outpass p, DateTime now) => switch (p.status) {
  _ when p.overAt(now) => 'Not used. It ran until ${Fmt.dayTimeIn(p.backBy, now)}',
  PassStatus.requested => 'Waiting for a guardian’s signature',
  PassStatus.consented => 'Signed. Waiting for the warden’s stamp',
  PassStatus.approved => 'Stamped. Leaves ${Fmt.dayTimeIn(p.leaveAt, now)}',
  PassStatus.out =>
    p.lateAt(now)
        ? 'Late. Was due back ${Fmt.at(p.backBy, now)}'
        : 'Out. Back ${Fmt.by(p.backBy, now)}',
  PassStatus.returned => 'Back ${Fmt.at(p.inAt!, now)}${p.lateAt(now) ? ', late' : ''}',
  PassStatus.declined => 'Declined by the ${(p.declinedBy ?? Role.warden).label.toLowerCase()}',
  PassStatus.cancelled => 'Taken back',
};

class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(double.infinity, 3), painter: _PerforationPainter());
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Hues.slipInk.withValues(alpha: .38)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (var x = 7.0; x < size.width - 6; x += 8.5) {
      canvas.drawLine(Offset(x, 1.5), Offset(x + 3.6, 1.5), p);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => false;
}
