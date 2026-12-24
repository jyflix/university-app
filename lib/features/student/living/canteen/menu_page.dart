import '../../../../core/core.dart';
import '../money/ask_guardian.dart';
import 'dish_row.dart';
import 'flight.dart';
import 'order_page.dart';
import 'order_time.dart';
import 'tray_bar.dart';
import 'tray_sheet.dart';

enum _Sift {
  popular('Popular today', Icons.local_fire_department_rounded),
  quick('Under 5 minutes', Icons.bolt_rounded),
  veg('Vegetarian', Icons.eco_rounded),
  safe('Safe for me', Icons.verified_user_rounded);

  const _Sift(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The canteen menu. Dishes fly onto a steel tray, and paying sends the tray
/// through the kitchen hatch.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, this.start = const {}});

  /// What is already on the tray.
  final Map<String, int> start;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  /// What was asked for, and the part of it that has landed on the tray.
  late final Map<String, int> _tray = Map.of(widget.start);
  late final Map<String, int> _landed = Map.of(widget.start);
  final _trayBar = GlobalKey<TrayBarState>();
  String _note = '';
  _Sift? _sift;
  bool _paying = false;

  /// Dishes that were added in spite of an allergy.
  final _accepted = <String>{};

  List<String> _warns(Dish d) => [for (final a in d.allergens) if (context.me.allergies.contains(a)) a];

  Future<void> _add(Dish d, Rect from) async {
    final warns = _warns(d);
    if (warns.isNotEmpty && !_accepted.contains(d.id)) {
      final sure = await confirm(context, title: '${d.name} has ${warns.join(' and ').toLowerCase()}', line: 'Your health record says you are allergic to it.', yes: 'Add it anyway', no: 'Leave it');
      if (!sure || !mounted) return;
      _accepted.add(d.id);
    }
    setState(() => _tray[d.id] = (_tray[d.id] ?? 0) + 1);
    final bar = _trayBar.currentState!;
    flyDish(context, d.id, from: from, to: () => bar.mounted ? bar.spotFor(d.id) : from, onLand: () {
      if (!mounted) return;
      Buzz.tap(context);
      setState(() => _landed[d.id] = (_landed[d.id] ?? 0) + 1);
      bar.hit(bar.spotFor(d.id).center.dx);
    });
  }

  void _setCount(String dish, int count) => setState(() {
        for (final m in [_tray, _landed]) {
          count == 0 ? m.remove(dish) : m[dish] = count;
        }
      });

  void _pay() {
    final order = context.campus.canteen.place(context.me.id, _tray, note: _note.trim());
    if (order == null) return;
    Buzz.tap(context);
    setState(() => _paying = true);
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: context.motion(const Duration(milliseconds: 260)),
      pageBuilder: (_, _, _) => OrderPage(order.id, fresh: true),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ));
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
    final me = context.me;
    final popular = {for (final (d, _) in canteen.bestSellers.take(6)) d.id};
    final last = canteen.of(me.id).where((o) => o.status == OrderStatus.collected && o.lines.keys.every((id) => !canteen.dish(id).soldOut)).firstOrNull;
    return CampusPage(
      title: 'Canteen',
      lead: _queue(canteen),
      footer: _footer(context, canteen),
      children: [
        ChoiceWrap<_Sift>(
          scroll: true,
          options: {for (final s in _Sift.values) if (s != _Sift.safe || me.allergies.isNotEmpty) s: s.label},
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
              child: SlipNote(paper: Paper.pink, icon: Icons.replay_rounded, title: 'Same as last time', line: canteen.nameOf(last), figure: Fmt.rupees(canteen.priceOf(last.lines))),
            ),
          ),
        for (final s in MenuSection.values) ..._section(s, [for (final d in canteen.inSection(s)) if (_keeps(d, popular)) d]),
      ],
    );
  }

  static String _queue(CanteenStore canteen) {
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
          for (final (i, d) in dishes.indexed) DishRow(d, key: ValueKey(d.id), onTray: _tray[d.id] ?? 0, warns: _warns(d), onAdd: (from) => _add(d, from), rule: i < dishes.length - 1),
        ];

  Widget _footer(BuildContext context, CanteenStore canteen) {
    final h = context.hues;
    final total = canteen.priceOf(_tray);
    final wallet = context.watch<WalletStore>();
    final refusal = total == 0 ? null : wallet.refusal(context.me.id, total);
    final short = total > wallet.balance(context.me.id);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TrayBar(key: _trayBar, lines: _landed, onTap: () => showTraySheet(context, read: () => _tray, onCount: _setCount, note: _note, onNote: (text) => _note = text)),
      Fold(
        open: _tray.isNotEmpty,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (refusal != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(children: [
                Icon(Icons.account_balance_wallet_rounded, size: 19, color: h.bad),
                const SizedBox(width: 8),
                Expanded(child: Text(refusal, style: T.small.weight(600).tint(h.bad))),
              ]),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RollingNumber(total, prefix: '₹', style: T.figure.size(28)),
              const SizedBox(height: 2),
              Text('About ${canteen.waitFor(_tray)} min', style: T.small.tint(h.inkSoft)),
            ]),
            const SizedBox(width: 18),
            Expanded(
              child: refusal == null
                  ? CampusButton('Pay and send it in', busy: _paying, onTap: _tray.isEmpty ? null : _pay)
                  : CampusButton('Ask ${guardianOf(context).first}', tone: Tone.quiet, icon: Icons.chat_bubble_rounded, onTap: () => short ? askForMoney(context) : askForLimit(context)),
            ),
          ]),
        ]),
      ),
    ]);
  }
}
