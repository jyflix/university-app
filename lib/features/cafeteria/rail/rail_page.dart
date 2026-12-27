import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../kitchen/kitchen_scene.dart';
import '../mess/mess_row.dart';
import '../orders.dart';
import 'kitchen_say.dart';
import 'open_dishes.dart';
import 'order_care.dart';
import 'order_row.dart';
import 'pause_sign.dart';
import 'walk_in_page.dart';

/// The cook's home: the kitchen with its tickets, and under it the same orders
/// as large rows.
class RailPage extends StatefulWidget {
  const RailPage({super.key});

  @override
  State<RailPage> createState() => _RailPageState();
}

class _RailPageState extends State<RailPage> {
  final _scroll = PageScroll();

  /// Whether a ticket has been pulled. Until then, arrows under the oldest one
  /// show how.
  bool _pulled = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _step(Order o) => context.campus.canteen.advance(o.id);

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final ink = KitchenLight(hour, dark: context.hues.dark).ink;
    final say = kitchenSay(canteen, now);
    // On a short screen the name of the canteen is left out, so that the stove
    // has more room.
    final short =
        MediaQuery.sizeOf(context).height < 720 || MediaQuery.textScalerOf(context).scale(10) > 12;
    final headline = SceneTitle(
      say.line,
      above: short ? null : University.canteen,
      below: say.below,
      ink: ink,
      oneLine: true,
    );
    final next = nextUp(canteen);
    return SceneHome(
      title: 'Rail',
      height: 470,
      picture: 214,
      ink: ink,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: headline,
      scene: KitchenScene(
        orders: canteen.rail,
        clear: SceneTitle.clearOf(context, headline),
        hour: hour,
        now: now,
        served: canteen.servedToday,
        scroll: _scroll,
        hint: !_pulled,
        onOpen: (o) => showOrderSheet(context, o),
        onStep: (o) {
          _step(o);
          if (!_pulled) setState(() => _pulled = true);
        },
      ),
      children: [
        const OutageLine('canteen'),
        const SizedBox(height: 18),
        if (next == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EmptyState(
              compact: true,
              title: 'Nothing to cook',
              line: 'Wipe the counter. Someone will be hungry in a minute.',
            ),
          )
        else
          CampusButton(
            next.status.stepFor(next.token),
            icon: next.status.stepIcon,
            onTap: () => _step(next),
          ),
        const SizedBox(height: 8),
        CampusButton(
          'Someone at the counter',
          icon: Icons.point_of_sale_rounded,
          tone: Tone.quiet,
          onTap: () => context.push(const WalkInPage()),
        ),
        const PauseSign(small: true),
        const OpenDishes(),
        for (final s in const [OrderStatus.placed, OrderStatus.cooking, OrderStatus.ready])
          if (canteen.withStatus(s) case final orders when orders.isNotEmpty) ...[
            SectionHead(s.spot),
            for (final (i, o) in orders.indexed)
              OrderRow(
                o,
                now,
                key: ValueKey(o.id),
                last: i == orders.length - 1,
                onStep: () => _step(o),
              ),
          ],
        const MessRow(),
      ],
    );
  }
}
