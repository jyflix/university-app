import '../../../../core/core.dart';
import 'dish_rating.dart';
import 'kitchen_hatch.dart';
import 'menu_page.dart';
import 'order_time.dart';
import 'token.dart';

/// The page of one order, from the token on the rail to the rating after the
/// meal. The token hangs out of the printer under the kitchen hatch.
class OrderPage extends StatefulWidget {
  const OrderPage(this.id, {super.key, this.tray});
  final String id;

  /// The size the tray had on the menu, when the order has just been paid for and
  /// the tray is flying in. Null when the page is opened later.
  final Size? tray;

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  late bool _in = widget.tray == null;
  late bool _printed = widget.tray == null;
  bool _tearing = false;
  final _token = GlobalKey();
  final _after = GlobalKey();

  void _again(Order o) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => MenuPage(start: o.status == OrderStatus.collected ? o.lines : const {}),
    ),
  );

  /// Calls [f] after this frame. When motion is turned down, a slip reports that
  /// it is done while the page is still being built, and `setState` would fail.
  void _soon(VoidCallback f) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? f() : null);

  void _collect(Order o) {
    if (o.status == OrderStatus.ready) context.campus.canteen.advance(o.id);
    _soon(_showRating);
  }

  /// Scrolls to the flower for the rating, which is below the token.
  void _showRating() {
    final box = _after.currentContext;
    if (box == null || !box.mounted) return;
    Scrollable.ensureVisible(
      box,
      alignment: .42,
      duration: context.motion(Moves.settle),
      curve: Moves.ease,
    );
  }

  Future<void> _cancel(Order o) async {
    final canteen = context.campus.canteen;
    final sure = await confirm(
      context,
      title: 'Cancel token ${o.token}?',
      line: '${Fmt.rupees(o.total)} goes back into your wallet.',
      yes: 'Cancel the order',
    );
    if (sure) canteen.cancel(o.id);
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    if (!context.campus.has(AppLink(LinkKind.order, widget.id))) {
      return const GonePage(
        title: 'Canteen',
        line: 'This token is not on the rail any more.',
        action: 'See the menu',
        link: AppLink(LinkKind.order),
      );
    }
    final o = canteen.order(widget.id);
    final now = context.watchNow();
    final live = o.live;
    final token = Stamped(
      key: _token,
      down: o.status == OrderStatus.cancelled,
      at: const Alignment(.75, .95),
      stamp: const RubberStamp('CANCELLED', color: Hues.stampRed, size: 25),
      child: CounterToken(
        o,
        torn: _tearing || o.status == OrderStatus.collected,
        onTorn: () => _soon(() => _collect(o)),
      ),
    );
    return CampusPage(
      title: switch (o.status) {
        _ when !_in => 'Sending it in',
        OrderStatus.placed => 'On the rail',
        OrderStatus.cooking => 'Cooking now',
        OrderStatus.ready => 'Come and get it',
        OrderStatus.collected => 'Enjoy it',
        OrderStatus.cancelled => 'Cancelled',
      },
      footer: o.status == OrderStatus.ready
          ? CampusButton(
              'Tear off the stub and collect',
              icon: Icons.restaurant_rounded,
              busy: _tearing,
              onTap: () => setState(() => _tearing = true),
            )
          : null,
      children: [
        const SizedBox(height: 8),
        KitchenHatch(o, tray: widget.tray, onIn: () => mounted ? setState(() => _in = true) : null),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          // The printer hides what is still inside it. Once the token is out,
          // its stub needs room to fall.
          child: _printed
              ? SlipHero(id: '${LinkKind.order}-${o.id}', child: token)
              : PrintOut(
                  play: _in,
                  onDone: () => _soon(() => setState(() => _printed = true)),
                  child: token,
                ),
        ),
        const SizedBox(height: 24),
        // Shown once the tray is with the cook, and hidden while the stub falls.
        IgnorePointer(
          ignoring: !_in,
          child: AnimatedOpacity(
            opacity: !_in || _tearing && live ? 0 : 1,
            duration: context.motion(_in && !_tearing ? Moves.settle : Moves.quick),
            child: Swap(
              key: _after,
              child: Column(
                key: ValueKey(o.status),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._next(context, canteen, o, now),
                  if (!live) ...[
                    const SizedBox(height: 18),
                    CampusButton(
                      o.status == OrderStatus.collected
                          ? 'Order the same again'
                          : 'Look at the menu',
                      tone: Tone.quiet,
                      onTap: () => _again(o),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _next(BuildContext context, CanteenStore canteen, Order o, DateTime now) {
    final link = AppLink(LinkKind.order, o.id);
    final cook = context.campus.people.persona(Role.cafeteria).first;
    final left = canteen.minutesLeft(o, now), ahead = canteen.aheadOf(o);
    return switch (o.status) {
      OrderStatus.placed => [
        _Say(
          'About $left minutes',
          ahead == 0
              ? 'Yours is next. $cook takes tokens from the left.'
              : '${Fmt.plural(ahead, 'token')} ${ahead == 1 ? 'is' : 'are'} ahead of yours. $cook takes them in order.',
        ),
        Handoff(to: Role.cafeteria, doing: 'to cook it', link: link),
        const SizedBox(height: 8),
        CampusButton(
          'Cancel and get ${Fmt.rupees(o.total)} back',
          tone: Tone.ghost,
          onTap: () => _cancel(o),
        ),
      ],
      OrderStatus.cooking => [
        _Say(
          left == 1 ? 'A minute or so' : 'About $left minutes',
          'It is on the fire, so it can no longer be cancelled.',
        ),
        Handoff(to: Role.cafeteria, doing: 'to finish it', link: link),
      ],
      OrderStatus.ready => [
        const _Say('It waits at counter 2', 'Show the token and keep the top half.'),
      ],
      OrderStatus.collected => [
        _Say(
          'How was it?',
          o.rating == null
              ? 'One petal is poor, five are the whole flower.'
              : 'Counted. You can still change your mind.',
        ),
        DishRating(value: o.rating, onRate: (n) => canteen.rate(o.id, n)),
      ],
      OrderStatus.cancelled => [
        _Say(o.why ?? 'Nothing was cooked', '${Fmt.rupees(o.total)} is back in your wallet.'),
      ],
    };
  }
}

class _Say extends StatelessWidget {
  const _Say(this.line, this.sub);
  final String line;
  final String sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line, style: T.title),
        const SizedBox(height: 4),
        Text(sub, style: T.body.tint(context.hues.inkSoft)),
      ],
    ),
  );
}
