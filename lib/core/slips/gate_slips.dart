import 'package:material_ui/material_ui.dart';

import '../campus/gate.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import 'slip.dart';
import 'stamps.dart';

/// The lilac visitor pass. The guard stamps it when the visitor comes in, leaves
/// or is turned away.
class VisitorSlip extends StatelessWidget {
  const VisitorSlip(this.visitor, {super.key, this.lift = 1, this.compact = false});
  final Visitor visitor;
  final double lift;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final host = context.campus.people.find(visitor.hostId);
    final v = visitor;
    final stamp = switch (v.status) {
      VisitorStatus.expected => null,
      VisitorStatus.inside => RubberStamp(
        'INSIDE',
        sub: v.inAt == null ? null : Fmt.time(v.inAt!).toUpperCase(),
        size: 21,
      ),
      VisitorStatus.left => RubberStamp(
        'LEFT',
        sub: v.outAt == null ? null : Fmt.time(v.outAt!).toUpperCase(),
        size: 21,
      ),
      VisitorStatus.turnedAway => RubberStamp(
        'TURNED AWAY',
        sub: v.outAt == null ? null : Fmt.time(v.outAt!).toUpperCase(),
        color: Hues.stampRed,
        size: 18,
      ),
    };
    return Stamped(
      key: ValueKey(v.id),
      down: stamp != null,
      says: v.status,
      at: const Alignment(.9, 0),
      corner: compact ? null : const Offset(18, 16),
      stamp: stamp ?? const SizedBox.shrink(),
      child: Slip(
        paper: Paper.lilac,
        lift: lift,
        bottom: compact ? SlipEdge.plain : SlipEdge.cut,
        padding: compact ? Slip.small : const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    v.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.weight(700),
                  ),
                  Text(
                    '${v.purpose}, for ${host?.first ?? 'the office'}. ${Fmt.time(v.expectedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.weight(540).tint(Hues.slipInkSoft),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SlipHead(title: 'Visitor pass', number: v.code, issuer: University.mainGate),
                  const SizedBox(height: 14),
                  SlipField('Visitor', v.name, strong: true),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: SlipField('Here for', v.purpose)),
                      const SizedBox(width: 18),
                      Expanded(child: SlipField('Meeting', host?.styled ?? 'The office')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: SlipField('Expected', Fmt.dayTime(v.expectedAt, now))),
                      const SizedBox(width: 18),
                      Expanded(child: SlipField('Vehicle', v.vehicle ?? 'On foot')),
                    ],
                  ),
                  const SizedBox(height: 44),
                ],
              ),
      ),
    );
  }
}

/// The slip for a parcel that waits at the main gate. Its owner reads the four
/// digits on it to the guard and gets the parcel.
class ParcelSlip extends StatelessWidget {
  const ParcelSlip(this.parcel, {super.key, this.showCode = false, this.lift = 1});
  final Parcel parcel;

  /// Shows the four digits while the parcel waits. Only for its owner.
  final bool showCode;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final who = context.campus.people.byId(parcel.personId);
    return Stamped(
      down: !parcel.waiting,
      at: const Alignment(.86, 0),
      stamp: const RubberStamp('COLLECTED', size: 19),
      child: Slip(
        paper: Paper.lilac,
        lift: lift,
        padding: Slip.small,
        child: Row(
          children: [
            const Icon(Icons.inventory_2_rounded, color: Hues.slipInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showCode ? parcel.carrier : who.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.weight(700),
                  ),
                  Text(
                    '${showCode ? 'At ${University.mainGate}' : parcel.carrier}, ${Fmt.ago(parcel.at, now)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.weight(540).tint(Hues.slipInkSoft),
                  ),
                ],
              ),
            ),
            if (showCode && parcel.waiting)
              Text(parcel.otp.split('').join(' '), style: T.figure.size(24)),
          ],
        ),
      ),
    );
  }
}
