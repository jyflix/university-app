import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../orders.dart';
import 'who_sheet.dart';

/// Somebody stands at the counter and says what they want. Dishes are tapped
/// as they are said, the money is taken, and the token prints.
class WalkInPage extends StatefulWidget {
  const WalkInPage({super.key});

  @override
  State<WalkInPage> createState() => _WalkInPageState();
}

class _WalkInPageState extends State<WalkInPage> {
  final _lines = <String, int>{};
  Person? _who;

  /// Set once the money is taken.
  Order? _order;
  bool _out = false;

  void _change(Dish d, int by) {
    final n = (_lines[d.id] ?? 0) + by;
    if (n > d.stock) return say(context, 'Only ${d.stock} ${d.name} left', icon: Icons.warning_rounded, paper: Paper.pink);
    Buzz.tap(context);
    setState(() => n <= 0 ? _lines.remove(d.id) : _lines[d.id] = n);
  }

  Future<void> _ask() async {
    final who = await showWhoSheet(context);
    if (who != null && mounted) setState(() => _who = who);
  }

  void _take() {
    final canteen = context.campus.canteen;
    final o = canteen.walkIn(_who?.id ?? walkInId, _lines);
    // A walk-in does not touch the stock by itself.
    _lines.forEach((id, n) => canteen.setStock(id, canteen.dish(id).stock - n));
    Buzz.thud(context);
    setState(() => _order = o);
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    if (_order case final o?) return _printed(o);
    final h = context.hues;
    final total = canteen.priceOf(_lines);
    final dangers = dangersIn(context.campus, _lines.keys, _who?.id ?? walkInId);
    return CampusPage(
      title: 'At the counter',
      lead: _lines.isEmpty ? 'Tap what they ask for.' : 'Tap a number to take one off.',
      footer: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Resize(
          alignment: Alignment.topLeft,
          child: _lines.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text([for (final e in _lines.entries) '${e.value} ${canteen.dish(e.key).name}'].join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: T.label.tint(h.inkSoft)),
                ),
        ),
        CampusButton(_lines.isEmpty ? 'Nothing on it yet' : 'Take ${Fmt.rupees(total)} and print', icon: Icons.print_rounded, onTap: _lines.isEmpty ? null : _take),
      ]),
      children: [
        Press(
          onTap: _ask,
          give: .98,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              if (_who case final p?) FaceAvatar.of(p, size: 48) else const GlyphDisc(Icons.person_search_rounded, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_who?.name ?? 'No name on it', style: T.lead),
                  Text(_who == null ? 'They get only a number. Tap to find them.' : 'They hear when it is ready', style: T.small.tint(h.inkSoft)),
                ]),
              ),
              if (_who != null) RoundButton(Icons.close_rounded, label: 'No name', onTap: () => setState(() => _who = null)),
            ]),
          ),
        ),
        for (final (d, what) in dangers)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(Icons.warning_rounded, size: 20, color: h.bad),
              const SizedBox(width: 8),
              Expanded(child: Text('${_who!.first} is allergic to $what. ${d.name} has them.', style: T.label.tint(h.bad))),
            ]),
          ),
        for (final s in MenuSection.values) ...[
          SectionHead(s.label, top: 22),
          LayoutBuilder(builder: (context, box) {
            final wide = (box.maxWidth - 20) / 3;
            return Wrap(spacing: 10, runSpacing: 14, children: [
              for (final d in canteen.inSection(s)) SizedBox(width: wide, child: _DishTile(d, _lines[d.id] ?? 0, onAdd: () => _change(d, 1), onLess: () => _change(d, -1))),
            ]);
          }),
        ],
      ],
    );
  }

  Widget _printed(Order o) => CampusPage(
        title: 'Token ${o.token}',
        lead: 'Tear it off and give them the number.',
        footer: CampusButton('Clip it on the rail', icon: Icons.attach_file_rounded, busy: !_out, onTap: () => Navigator.pop(context)),
        children: [
          const SizedBox(height: 10),
          const _Printer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: PrintOut(onDone: () => afterFrame(this, () => setState(() => _out = true)), child: TokenSlip(o, showName: true)),
          ),
        ],
      );
}

/// One dish to tap, with how many are on the order.
class _DishTile extends StatelessWidget {
  const _DishTile(this.d, this.n, {required this.onAdd, required this.onLess});
  final Dish d;
  final int n;
  final VoidCallback onAdd;
  final VoidCallback onLess;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Stack(clipBehavior: Clip.none, children: [
      Press(
        onTap: d.soldOut ? null : onAdd,
        give: .92,
        label: '${d.name}, ${Fmt.rupees(d.price)}${d.soldOut ? ', sold out' : ''}${n > 0 ? ', $n on the order' : ''}',
        child: SizedBox(
          width: double.infinity,
          child: Column(children: [
            AnimatedContainer(
              duration: context.motion(Moves.brisk),
              curve: Moves.ease,
              padding: const EdgeInsets.all(8),
              decoration: ShapeDecoration(color: n > 0 ? h.bloomWash : h.well.withValues(alpha: .55), shape: Corners.soft(22)),
              child: Center(child: DishPicture(d.id, size: 72, faint: d.soldOut)),
            ),
            const SizedBox(height: 6),
            Text(d.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: T.small.weight(600).tint(d.soldOut ? h.inkFaint : h.ink)),
            Text(d.soldOut ? 'Sold out' : Fmt.rupees(d.price), style: T.figureSmall.size(14).tint(h.inkSoft)),
          ]),
        ),
      ),
      if (n > 0)
        Positioned(
          right: -4,
          top: -6,
          child: Press(
            onTap: onLess,
            give: .8,
            label: 'One ${d.name} less',
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Container(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                decoration: BoxDecoration(color: h.bloom, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: RollingNumber(n, style: T.figure.tint(h.onBloom), duration: const Duration(milliseconds: 260)),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// The slot the token comes out of.
class _Printer extends StatelessWidget {
  const _Printer();

  @override
  Widget build(BuildContext context) {
    final light = KitchenLight(12, dark: context.hues.dark);
    return Container(
      height: 38,
      decoration: BoxDecoration(color: light.on(KitchenLight.iron), borderRadius: BorderRadius.circular(10)),
      alignment: const Alignment(0, .9),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 5),
      child: Container(height: 8, decoration: BoxDecoration(color: const Color(0xFF120D1C), borderRadius: BorderRadius.circular(4))),
    );
  }
}
