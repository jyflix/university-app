import '../../../core/core.dart';
import 'receive_form.dart';
import 'shelf.dart';

/// Everything the couriers left at the gate.
class ShelfPage extends StatelessWidget {
  const ShelfPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final waiting = gate.waitingParcels;
    final oldest = waiting.isEmpty ? null : waiting.reduce((a, b) => a.at.isBefore(b.at) ? a : b);
    final done = [
      for (final p in gate.parcels)
        if (!p.waiting) p,
    ]..sort((a, b) => b.collectedAt!.compareTo(a.collectedAt!));
    return CampusPage(
      title: 'Parcels',
      lead: oldest == null
          ? null
          : '${Fmt.plural(waiting.length, 'parcel')} on the shelf. The oldest is for ${context.campus.people.byId(oldest.personId).first}, ${Fmt.ago(oldest.at, now)}.',
      footer: CampusButton(
        'Take one in',
        icon: Icons.add_box_rounded,
        onTap: () => context.push(const ReceiveForm()),
      ),
      children: [
        const SizedBox(height: 6),
        ParcelShelf(waiting),
        if (done.isNotEmpty) const SectionHead('Handed over'),
        for (final p in done.take(12))
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(context.campus.people.byId(p.personId)),
            title: context.campus.people.byId(p.personId).name,
            sub: '${p.carrier}, ${Fmt.dayTimeIn(p.collectedAt!, now)}',
            onTap: () => context.openLink(AppLink(LinkKind.parcel, p.id)),
            rule: p != done.take(12).last,
          ),
      ],
    );
  }
}
