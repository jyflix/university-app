import '../../../../core/core.dart';
import '../canteen/menu_page.dart';
import '../mess/mess_page.dart';
import '../mess/mess_time.dart';
import '../mess/mess_tray.dart';

/// The canteen on the "Living" tab: the token of the open order, or else some
/// dishes to choose from.
class CanteenPart extends StatelessWidget {
  const CanteenPart({super.key});

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final order = canteen.liveOrderOf(context.me.id);
    final h = context.hues;
    if (order != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHead(
            'Your order',
            top: 14,
            action: 'Menu',
            onAction: () => context.openLink(const AppLink(LinkKind.order)),
          ),
          Press(
            onTap: () => context.openLink(AppLink(LinkKind.order, order.id)),
            give: .98,
            child: SlipHero(
              id: '${LinkKind.order}-${order.id}',
              child: TokenSlip(order, compact: true),
            ),
          ),
        ],
      );
    }
    final ahead = canteen.withStatus(OrderStatus.placed).length;
    final dishes = [
      for (final (d, _) in canteen.bestSellers)
        if (!d.soldOut && !d.allergens.any(context.me.allergies.contains)) d,
    ].take(8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Hungry now',
          top: 14,
          action: 'Menu',
          onAction: () => context.openLink(const AppLink(LinkKind.order)),
        ),
        Text(
          canteen.paused
              ? 'The kitchen is catching up. Phones may order again ${Fmt.at(canteen.pausedUntil!, context.watchNow())}.'
              : '${ahead == 0
                    ? 'Nobody is'
                    : ahead == 1
                    ? 'One token is'
                    : '$ahead tokens are'} waiting at the canteen. Food takes about ${canteen.waitMinutes} minutes.',
          style: T.body.tint(h.inkSoft),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 96 + MediaQuery.textScalerOf(context).scale(42),
          child: OverflowBox(
            maxWidth: MediaQuery.sizeOf(context).width,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.page),
              children: [
                for (final d in dishes)
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: Press(
                      onTap: () => context.push(MenuPage(start: {d.id: 1})),
                      hint: 'Puts it on a tray',
                      child: SizedBox(
                        width: 100,
                        child: Column(
                          children: [
                            DishPicture(d.id, size: 92),
                            const SizedBox(height: 6),
                            Text(
                              d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.small.weight(620).tint(h.ink),
                            ),
                            Text(Fmt.rupees(d.price), style: T.small.tint(h.inkSoft)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The mess on the "Living" tab: the meal that is on or comes next, on its tray.
class MessPart extends StatelessWidget {
  const MessPart({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final canteen = context.watch<CanteenStore>();
    final now = context.watchNow();
    final me = context.me;
    final next = nextMeal(now);
    final meal = next.meal;
    final coming = next.today ? canteen.coming(meal, me.id) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          next.today ? '${meal.label} at the mess' : 'Breakfast tomorrow',
          action: 'This week',
          onAction: () => context.push(const MessPage()),
        ),
        Press(
          onTap: () => context.push(const MessPage()),
          give: .985,
          child: Row(
            children: [
              MessTray(meal.on(next.day), width: 154, skipped: coming == false),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listFood(meal.on(next.day)),
                      style: T.lead.size(17).weight(600).tint(coming == false ? h.inkSoft : h.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      next.now ? 'On now, until ${meal.closes}' : meal.hours,
                      style: T.small.tint(h.inkSoft),
                    ),
                    if (next.today)
                      Text('${canteen.headcount(meal)} are coming', style: T.small.tint(h.inkSoft)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (next.today) ...[
          const SizedBox(height: 18),
          ChoiceBar<bool?>(
            options: const {true: 'I’ll eat', false: 'Skip it'},
            value: coming,
            onChanged: (v) => canteen.rsvp(meal, me.id, yes: v!),
          ),
          Fold(
            open: coming != null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                coming == true ? 'The kitchen counts on you.' : 'The kitchen cooks one plate less.',
                style: T.small.tint(h.inkSoft),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
