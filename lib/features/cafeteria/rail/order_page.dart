import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../kitchen/kitchen_scene.dart';
import '../orders.dart';
import 'order_care.dart';
import 'order_row.dart';

/// The page of one order: the kitchen with only its ticket in it, what was
/// ordered, and what has happened to it so far.
class OrderPage extends StatelessWidget {
  const OrderPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final now = context.watchNow();
    final o = canteen.orders.where((o) => o.id == id).firstOrNull;
    if (o == null) {
      return const GonePage(
        title: 'Order',
        line: 'This ticket is no longer on the rail.',
        action: 'See the rail',
        link: AppLink(LinkKind.order),
      );
    }
    final hour = now.hour + now.minute / 60;
    final ink = KitchenLight(hour, dark: context.hues.dark).ink;
    final headline = SceneTitle(
      'Token ${o.token}',
      above: nameOn(context.campus, o),
      below: _line(canteen, o, now),
      ink: ink,
      oneLine: true,
    );
    void step() => canteen.advance(o.id);
    return ScenePage(
      title: 'Token ${o.token}',
      height: 440,
      picture: 200,
      ink: ink,
      edge: SceneEdge.flat,
      headline: headline,
      scene: (context, clear) => KitchenScene(
        orders: [if (o.live) o],
        through: o.live ? null : o,
        clear: clear,
        hour: hour,
        now: now,
        served: canteen.servedToday,
        hint: o.status == OrderStatus.placed,
        onStep: (_) => step(),
      ),
      footer: o.live ? CampusButton(o.status.step, icon: o.status.stepIcon, onTap: step) : null,
      children: [
        const SizedBox(height: 22),
        Stamped(
          down: o.status == OrderStatus.cancelled,
          at: const Alignment(.94, -.86),
          stamp: const RubberStamp('CANCELLED', color: Hues.stampRed, size: 24),
          child: SlipHero(id: '${LinkKind.order}-${o.id}', child: TokenSlip(o, showName: true)),
        ),
        const SizedBox(height: 10),
        DangerLines(o),
        if (o.status == OrderStatus.ready && o.personId == Cast.student) ...[
          const SizedBox(height: 14),
          Handoff(to: Role.student, doing: 'to pick it up', link: AppLink(LinkKind.order, o.id)),
        ],
        const SectionHead('So far'),
        Trail(_trail(context, o)),
        OrderExtras(o),
      ],
    );
  }

  static String _line(CanteenStore canteen, Order o, DateTime now) => switch (o.status) {
    OrderStatus.placed => 'On the rail for ${Fmt.span(now.difference(o.placedAt))}',
    OrderStatus.cooking =>
      shouldBeDone(canteen, o, now)
          ? 'On the stove, and should be done'
          : 'On the stove, ${Fmt.plural(cookingTime(canteen, o), 'minute')} in all',
    OrderStatus.ready =>
      'On the counter, waiting for ${nameOn(canteen.campus, o).split(' ').first}',
    OrderStatus.collected => 'Handed over at ${Fmt.time(o.collectedAt ?? now)}',
    OrderStatus.cancelled => 'Cancelled. The money went back.',
  };

  static List<TrailStep> _trail(BuildContext context, Order o) {
    final campus = context.campus;
    final who = campus.people.find(o.personId), cook = campus.people.persona(Role.cafeteria);
    String at(DateTime? d, String before) => d == null ? before : Fmt.time(d);
    return [
      TrailStep(
        'Ordered',
        sub: at(o.placedAt, ''),
        done: true,
        who: who,
        icon: Icons.receipt_long_rounded,
      ),
      if (o.status == OrderStatus.cancelled)
        TrailStep(
          'Taken off the rail',
          sub: o.why ?? 'Nothing was cooked',
          done: true,
          stopped: true,
          icon: Icons.close_rounded,
        )
      else ...[
        TrailStep(
          'On the stove',
          sub: at(o.startedAt, 'Next'),
          done: o.startedAt != null,
          who: cook,
        ),
        TrailStep(
          'On the counter',
          sub: at(o.readyAt, 'Then the bell rings'),
          done: o.readyAt != null,
          who: cook,
        ),
        TrailStep(
          'Handed over',
          sub: at(o.collectedAt, 'Against the token'),
          done: o.collectedAt != null,
          who: who,
          icon: Icons.front_hand_rounded,
        ),
      ],
      if (o.rating case final n?)
        TrailStep(
          '$n of 5 petals',
          sub: 'What they thought of it',
          done: true,
          who: who,
          icon: Icons.local_florist_rounded,
        ),
    ];
  }
}
