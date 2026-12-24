import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../kitchen/kitchen_scene.dart';
import '../mess/mess_row.dart';
import '../orders.dart';
import 'kitchen_say.dart';
import 'open_dishes.dart';
import 'order_care.dart';
import 'order_row.dart';
import 'walk_in_page.dart';

/// The kitchen, and under it the same orders as large rows. A tab of its own,
/// or a page with a way back when a link opened it.
class RailPage extends StatefulWidget {
  const RailPage({super.key, this.pushed = false});
  final bool pushed;

  @override
  State<RailPage> createState() => _RailPageState();
}

class _RailPageState extends State<RailPage> {
  final _scroll = ScrollController();

  /// The arrows under the oldest ticket stay until somebody pulled one.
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
    final headline = oneLineTitle(context, say.line, above: University.canteen, below: say.below, ink: ink);

    Widget scene(double clear) => KitchenScene(
          orders: canteen.rail,
          clear: clear,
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
        );

    final below = _below(context, canteen, now);
    if (widget.pushed) {
      return ScenePage(title: 'Rail', height: 470, picture: 210, ink: ink, edge: SceneEdge.flat, controller: _scroll, headline: IgnorePointer(child: headline), scene: (_, _) => scene(SceneTitle.clearOf(context, headline)), children: below);
    }
    return SceneHome(
      title: 'Rail',
      height: 470,
      ink: ink,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: IgnorePointer(child: headline),
      scene: scene(SceneTitle.clearOf(context, headline)),
      children: below,
    );
  }

  List<Widget> _below(BuildContext context, CanteenStore canteen, DateTime now) {
    final next = nextUp(canteen);
    return [
      const SizedBox(height: 18),
      if (next == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: EmptyState(compact: true, title: 'Nothing to cook', line: 'Wipe the counter. Somebody will be hungry in a minute.'),
        )
      else
        CampusButton(next.status.stepFor(next.token), icon: next.status.stepIcon, onTap: () => _step(next)),
      const SizedBox(height: 8),
      CampusButton('Someone at the counter', icon: Icons.point_of_sale_rounded, tone: Tone.quiet, onTap: () => context.push(const WalkInPage())),
      const OpenDishes(),
      for (final s in const [OrderStatus.placed, OrderStatus.cooking, OrderStatus.ready])
        if (canteen.withStatus(s) case final orders when orders.isNotEmpty) ...[
          SectionHead(s.spot),
          for (final (i, o) in orders.indexed) OrderRow(o, now, key: ValueKey(o.id), last: i == orders.length - 1, onStep: () => _step(o)),
        ],
      const MessRow(),
    ];
  }
}
