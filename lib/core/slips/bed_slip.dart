import '../core.dart';

/// The request for a bed in the hostel, or for a move to another room. The
/// warden stamps the number of the new room on it, or declines it.
class BedSlip extends StatelessWidget {
  const BedSlip(this.request, {super.key});
  final BedRequest request;

  @override
  Widget build(BuildContext context) {
    final b = request, now = context.watchNow();
    final who = context.campus.people.byId(b.personId), me = context.me;
    // Why somebody wants to move is between them and the warden. Nobody else
    // sees the reason.
    final open = me.id == who.id || me.role == Role.warden || b.from == null;
    return Stamped(
      down: b.status == BedStatus.given || b.status == BedStatus.declined,
      corner: b.status == BedStatus.declined ? const Offset(16, 40) : const Offset(18, 16),
      stamp: b.status == BedStatus.declined
          ? const RubberStamp('DECLINED', color: Hues.stampRed, size: 21)
          : RubberStamp.round(
              b.room ?? '',
              rim: University.hostel.toUpperCase(),
              sub: b.decidedAt == null ? null : Fmt.dayMonth(b.decidedAt!).toUpperCase(),
              size: 96,
            ),
      child: Slip(
        paper: Paper.canary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SlipHead(title: b.from == null ? 'A bed' : 'Another room', issuer: University.hostel),
            const SizedBox(height: 12),
            SlipField('Name', '${who.name}, ${Fmt.inside(who.title)}', strong: true),
            if (b.why.isNotEmpty && open) ...[
              const SizedBox(height: 8),
              SlipField('Why', b.why, maxLines: 3),
            ],
            if (b.reason != null && open) ...[
              const SizedBox(height: 8),
              Text('“${b.reason}”', style: T.body.weight(560).tint(Hues.stampRed)),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SlipField(
                        b.status == BedStatus.given ? 'Lived in' : 'Lives in',
                        b.from == null ? 'No room yet' : 'Room ${b.from}',
                      ),
                      const SizedBox(height: 8),
                      SlipField('Asked', Fmt.dayTime(b.at, now)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                StampSpot('Room', size: 96, used: !b.open),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
