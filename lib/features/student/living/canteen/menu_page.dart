import 'dart:math' as math;

import '../../../../core/core.dart';
import '../money/ask_guardian.dart';
import 'dish_row.dart';
import 'flight.dart';
import 'order_time.dart';
import 'send_route.dart';
import 'tray_bar.dart';
import 'tray_sheet.dart';

/// The filters above the menu.
enum _Sift {
  popular('Popular today', Icons.local_fire_department_rounded),
  quick('Under 5 minutes', Icons.bolt_rounded),
  veg('Vegetarian', Icons.eco_rounded),
  safe('Safe for me', Icons.verified_user_rounded);

  const _Sift(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The menu of the canteen. A tap on a dish puts it on the steel tray at the
/// foot, and paying sends the tray to the kitchen on the page of the order.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, this.start = const {}});

  /// What is on the tray at the start: dish ids and how many of each. When it is
  /// empty, the student finds the tray as they left it.
  final Map<String, int> start;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  /// What the student has chosen, and the part of it that has landed on the tray.
  /// The rest is still in the air. Both map dish ids to how many of each.
  late final Map<String, int> _tray;
  late final Map<String, int> _landed = Map.of(_tray);
  final _trayBar = GlobalKey<TrayBarState>();
  String _note = '';
  _Sift? _sift;
  bool _paying = false;

  /// Dishes the student has added in spite of an allergy. The question is not
  /// asked again for these.
  final _accepted = <String>{};

  /// One sentence for each dish that had to come off the tray.
  List<String> _gone = const [];

  /// Whether the guardian has been asked for money or for a higher daily limit.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    final trays = context.campus.canteen.trays, me = context.read<Session>().me.id;
    if (widget.start.isNotEmpty) trays[me] = Map.of(widget.start);
    _tray = trays.putIfAbsent(me, () => {});
  }

  /// Runs whenever the kitchen changes something, and takes off the tray what has
  /// run out meanwhile.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canteen = context.campus.canteen;
    final short = [
      for (final e in _tray.entries)
        if (e.value > canteen.dish(e.key).stock) canteen.dish(e.key),
    ];
    if (short.isEmpty || _paying) return;
    _gone = [
      for (final d in short)
        d.soldOut
            ? '${d.name} has sold out, so it is off your tray.'
            : '${d.name}: only ${d.stock} left.',
    ];
    for (final d in short) {
      _put(d.id, d.stock);
    }
  }

  void _put(String dish, int count) {
    for (final m in [_tray, _landed]) {
      count == 0 ? m.remove(dish) : m[dish] = count;
    }
  }

  List<String> _warns(Dish d) => [
    for (final a in d.allergens)
      if (context.me.allergies.contains(a)) a,
  ];

  Future<void> _add(Dish d, Rect from) async {
    final warns = _warns(d);
    if (warns.isNotEmpty && !_accepted.contains(d.id)) {
      final sure = await confirm(
        context,
        title: '${d.name} has ${warns.join(' and ').toLowerCase()}',
        line: 'Your health record says you are allergic to it.',
        yes: 'Add it anyway',
        no: 'Leave it',
      );
      if (!sure || !mounted || (_tray[d.id] ?? 0) >= d.stock) return;
      _accepted.add(d.id);
    }
    setState(() {
      _tray[d.id] = (_tray[d.id] ?? 0) + 1;
      _gone = const [];
    });
    final bar = _trayBar.currentState!;
    flyDish(
      context,
      d.id,
      from: from,
      to: () => bar.mounted ? bar.spotFor(d.id) : from,
      onLand: () {
        if (!mounted) return;
        Buzz.tap(context);
        // The dish may have run out while it was in the air.
        final n = math.min((_landed[d.id] ?? 0) + 1, _tray[d.id] ?? 0);
        if (n > 0) setState(() => _landed[d.id] = n);
        bar.hit(bar.spotFor(d.id).center.dx);
      },
    );
  }

  void _setCount(String dish, int count) => setState(() {
    _put(dish, count);
    _gone = const [];
  });

  void _pay() {
    final order = context.campus.canteen.place(context.me.id, _tray, note: _note.trim());
    if (order == null) return;
    context.campus.canteen.trays.remove(order.personId);
    Buzz.tap(context);
    setState(() => _paying = true);
    Navigator.of(context).pushReplacement(SendRoute(order, tray: _trayBar.currentContext!.size!));
  }

  Future<void> _ask({required bool short}) async {
    if (short) {
      if (!await askForMoney(context) || !mounted) return;
    } else {
      askForLimit(context);
    }
    setState(() => _asked = true);
  }

  bool _keeps(Dish d, Set<String> popular) => switch (_sift) {
    null => true,
    _Sift.popular => popular.contains(d.id),
    _Sift.quick => d.minutes < 5,
    _Sift.veg => d.diet == Diet.veg,
    _Sift.safe => _warns(d).isEmpty,
  };

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    context.watchNow();
    final me = context.me;
    final popular = {for (final (d, _) in canteen.bestSellers.take(6)) d.id};
    final last = canteen
        .of(me.id)
        .where(
          (o) =>
              o.status == OrderStatus.collected &&
              o.lines.keys.every((id) => !canteen.dish(id).soldOut),
        )
        .firstOrNull;
    return CampusPage(
      title: 'Canteen',
      lead: _queue(canteen),
      footer: _footer(context, canteen),
      children: [
        Fold(
          open: canteen.paused,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ShopSign(
              open: !canteen.paused,
              back: 'Back at ${Fmt.time(canteen.pausedUntil ?? context.campus.clock.now)}',
            ),
          ),
        ),
        ChoiceWrap<_Sift>(
          scroll: true,
          options: {
            for (final s in _Sift.values)
              if (s != _Sift.safe || me.allergies.isNotEmpty) s: s.label,
          },
          icons: {for (final s in _Sift.values) s: s.icon},
          isOn: (s) => s == _sift,
          onTap: (s) => setState(() => _sift = s == _sift ? null : s),
        ),
        if (last != null && _tray.isEmpty && _sift == null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Press(
              onTap: () => setState(() {
                _tray.addAll(last.lines);
                _landed.addAll(last.lines);
              }),
              give: .98,
              child: SlipNote(
                paper: Paper.pink,
                icon: Icons.replay_rounded,
                title: 'Same as last time',
                line: canteen.nameOf(last),
                figure: Fmt.rupees(canteen.priceOf(last.lines)),
              ),
            ),
          ),
        for (final s in MenuSection.values)
          ..._section(s, [
            for (final d in canteen.inSection(s))
              if (_keeps(d, popular)) d,
          ]),
      ],
    );
  }

  static String _queue(CanteenStore canteen) {
    if (canteen.paused) {
      return 'Too many tokens at once. Fill your tray and send it in ${Fmt.at(canteen.pausedUntil!, canteen.now)}.';
    }
    final ahead = canteen.withStatus(OrderStatus.placed).length;
    return switch (ahead) {
      0 => 'Nobody is waiting. Anything quick takes ${canteen.waitMinutes} minutes.',
      1 => 'One token is ahead of you. About ${canteen.waitMinutes} minutes.',
      _ => '$ahead tokens are ahead of you. About ${canteen.waitMinutes} minutes.',
    };
  }

  List<Widget> _section(MenuSection s, List<Dish> dishes) => dishes.isEmpty
      ? const []
      : [
          SectionHead(s.label, top: 22),
          for (final (i, d) in dishes.indexed)
            DishRow(
              d,
              key: ValueKey(d.id),
              onTray: _tray[d.id] ?? 0,
              warns: _warns(d),
              onAdd: (from) => _add(d, from),
              rule: i < dishes.length - 1,
            ),
        ];

  Widget _footer(BuildContext context, CanteenStore canteen) {
    final h = context.hues;
    final total = canteen.priceOf(_tray);
    final wallet = context.watch<WalletStore>();
    final refusal = total == 0 ? null : wallet.refusal(context.me.id, total);
    final short = total > wallet.balance(context.me.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlyingTray(
          child: TrayBar(
            key: _trayBar,
            lines: _landed,
            onTap: () => showTraySheet(
              context,
              read: () => _tray,
              onCount: _setCount,
              note: _note,
              onNote: (text) => _note = text,
            ),
          ),
        ),
        if (_gone.isNotEmpty) _Red(Icons.no_meals_rounded, _gone.join(' ')),
        Fold(
          open: _tray.isNotEmpty,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (refusal != null) _Red(Icons.account_balance_wallet_rounded, refusal),
              if (refusal != null && _asked)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Handoff(
                    to: Role.guardian,
                    doing: short ? 'to add money' : 'to raise it',
                    link: short ? const AppLink(LinkKind.wallet) : WalletStore.limit,
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RollingNumber(total, prefix: '₹', style: T.figure.size(28)),
                      const SizedBox(height: 2),
                      Text('About ${canteen.waitFor(_tray)} min', style: T.small.tint(h.inkSoft)),
                    ],
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: canteen.paused
                        ? CampusButton(
                            'Open again ${Fmt.at(canteen.pausedUntil!, canteen.now)}',
                            onTap: null,
                          )
                        : refusal == null
                        ? CampusButton(
                            'Pay and send it in',
                            busy: _paying,
                            onTap: _tray.isEmpty ? null : _pay,
                          )
                        : CampusButton(
                            _asked ? 'Asked just now' : 'Ask ${guardianOf(context).first}',
                            tone: Tone.quiet,
                            icon: _asked ? Icons.check_rounded : Icons.chat_bubble_rounded,
                            onTap: _asked ? null : () => _ask(short: short),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A red line that says what is wrong: a dish has run out, or the order cannot
/// be paid.
class _Red extends StatelessWidget {
  const _Red(this.icon, this.line);
  final IconData icon;
  final String line;

  @override
  Widget build(BuildContext context) {
    final red = context.hues.bad;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Icon(icon, size: 19, color: red),
          const SizedBox(width: 8),
          Expanded(child: Text(line, style: T.small.weight(600).tint(red))),
        ],
      ),
    );
  }
}
