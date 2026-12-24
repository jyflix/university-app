import '../../../core/core.dart';
import '../orders.dart';

/// Asks why, then takes the ticket off the rail, gives the money back and tells
/// whoever ordered. Something that ran out is sold out from then on.
Future<void> cancelOrder(BuildContext context, Order o) async {
  final campus = context.campus;
  final dishes = [for (final id in o.lines.keys) campus.canteen.dish(id)];
  final why = await showCampusSheet<({String says, Dish? out})>(
    context,
    title: 'Why cancel ${o.token}?',
    lead: campus.people.find(o.personId) == null ? 'Give them ${Fmt.rupees(o.total)} back from the till.' : '${Fmt.rupees(o.total)} goes back to ${nameOn(campus, o)}.',
    builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, children: [
      for (final d in dishes)
        CampusRow(leading: DishPicture(d.id, size: 44), title: '${d.name} ran out', sub: 'It also goes off the menu for today.', onTap: () => Navigator.pop(sheet, (says: '${d.name} ran out.', out: d))),
      CampusRow(leading: const GlyphDisc(Icons.undo_rounded), title: 'They changed their mind', onTap: () => Navigator.pop(sheet, (says: 'As you asked.', out: null))),
      CampusRow(leading: const GlyphDisc(Icons.schedule_rounded), title: 'We cannot make it in time', rule: false, onTap: () => Navigator.pop(sheet, (says: 'The kitchen could not make it in time.', out: null))),
    ]),
  );
  // It may have been cooked, or cancelled by its owner, while the sheet was up.
  if (why == null || o.status != OrderStatus.placed) return;
  campus.canteen.cancel(o.id);
  if (why.out case final d?) campus.canteen.setStock(d.id, 0);
  if (campus.people.find(o.personId) != null) {
    campus.inbox.send(to: o.personId, glyph: InboxGlyph.food, title: 'Token ${o.token} is cancelled', body: '${why.says} ${Fmt.rupees(o.total)} is back in your wallet.', link: AppLink(LinkKind.order, o.id));
  }
  if (context.mounted) say(context, 'Token ${o.token} is off the rail', paper: Paper.pink);
}
