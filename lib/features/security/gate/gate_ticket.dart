import '../../../core/core.dart';

/// The lower half of an outpass, as it lies on the desk while somebody waits:
/// who, until when, and the two places for the punch.
class GateTicket extends StatelessWidget {
  const GateTicket(this.pass, {super.key, this.short = false});
  final Outpass pass;

  /// Whether it shows only the name, the code and the places for the punch.
  final bool short;

  static const _pad = 18.0, _foot = 14.0;

  /// The middle of the next hole, counted from the lower left corner of a slip as
  /// wide as [slip]. The full `OutpassSlip` has its holes in the same places, a
  /// little higher: its [foot] is larger.
  static Offset holeOf(BuildContext context, Size slip, {required bool out, double foot = _foot}) {
    final line = MediaQuery.textScalerOf(context).scale(1) * 31.5;
    return Offset(
      _pad + 13 + (out ? 0 : (slip.width - 2 * _pad) / 2),
      foot + (line < 26 ? 26 : line) / 2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final now = context.watchNow();
    final late = pass.lateAt(now);
    return Slip(
      paper: Paper.canary,
      top: SlipEdge.zigzag,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(_pad, short ? 16 : 20, _pad, short ? 9 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            who.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.heading.size(20),
                          ),
                          if (!short) ...[
                            const SizedBox(height: 1),
                            Text(
                              'Room ${who.room ?? 'off campus'}, ${pass.destination}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.small.weight(540).tint(Hues.slipInkSoft),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(pass.code, style: T.figureSmall.size(17).tint(Hues.stampRed)),
                  ],
                ),
                if (!short) ...[
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Expanded(
                        child: _Mark(done: pass.consentAt != null, yes: 'Signed', no: 'Not signed'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Mark(done: pass.approvedAt != null, yes: 'Stamped', no: 'No stamp'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 7), child: DottedRule()),
          Padding(
            padding: EdgeInsets.fromLTRB(_pad, short ? 9 : 11, _pad, _foot),
            child: Row(
              children: [
                Expanded(
                  child: Punch(
                    label: 'Out',
                    time: pass.outAt == null ? null : Fmt.time(pass.outAt!),
                    through: context.hues.ground,
                  ),
                ),
                Expanded(
                  child: Punch(
                    label: pass.inAt == null
                        ? 'In, by ${sameDay(pass.backBy, now) ? Fmt.time(pass.backBy) : Fmt.dayIn(pass.backBy, now)}'
                        : (late ? 'In, late' : 'In'),
                    time: pass.inAt == null ? null : Fmt.time(pass.inAt!),
                    through: context.hues.ground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.done, required this.yes, required this.no});
  final bool done;
  final String yes;
  final String no;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        done ? Icons.verified_rounded : Icons.cancel_rounded,
        size: 18,
        color: done ? Hues.stampInk : Hues.stampRed,
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          done ? yes : no,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.small.weight(600).tint(done ? Hues.slipInk : Hues.stampRed),
        ),
      ),
    ],
  );
}
