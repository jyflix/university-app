import '../../../core/core.dart';

/// Changes one dish with big buttons: the price, what is left, sold out.
Future<void> showDishSheet(
  BuildContext context,
  Dish d, {
  required VoidCallback onSoldOut,
  required VoidCallback onBack,
  required VoidCallback onSpecial,
}) => showCampusSheet<void>(
  context,
  title: d.name,
  lead: d.note,
  builder: (_) => _DishSheet(d, onSoldOut: onSoldOut, onBack: onBack, onSpecial: onSpecial),
);

class _DishSheet extends StatelessWidget {
  const _DishSheet(
    this.d, {
    required this.onSoldOut,
    required this.onBack,
    required this.onSpecial,
  });
  final Dish d;
  final VoidCallback onSoldOut;
  final VoidCallback onBack;
  final VoidCallback onSpecial;

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final sold = canteen.bestSellers.where((b) => b.$1.id == d.id).firstOrNull?.$2 ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            DishPicture(d.id, size: 84, faint: d.soldOut),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                sold == 0
                    ? 'Nobody has had one today.'
                    : '${Fmt.plural(sold, 'portion')} sold today, ${Fmt.rupees(sold * d.price)} at this price.',
                style: T.body.tint(context.hues.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _BigStepper(
          'Price',
          d.price,
          prefix: '₹',
          by: 5,
          least: 5,
          onChanged: (n) => canteen.setPrice(d.id, n),
        ),
        _BigStepper(
          'Left today',
          d.stock,
          by: 5,
          least: 0,
          onChanged: (n) => canteen.setStock(d.id, n),
        ),
        const SizedBox(height: 18),
        CampusButton(
          d.soldOut ? 'Put it back on the menu' : 'Mark it sold out',
          icon: d.soldOut ? Icons.undo_rounded : Icons.block_rounded,
          onTap: () {
            Navigator.pop(context);
            d.soldOut ? onBack() : onSoldOut();
          },
        ),
        if (!d.soldOut) ...[
          const SizedBox(height: 8),
          CampusButton(
            'Make it today’s special',
            icon: Icons.push_pin_rounded,
            tone: Tone.quiet,
            onTap: () {
              Navigator.pop(context);
              onSpecial();
            },
          ),
        ],
      ],
    );
  }
}

/// A number with a large minus and a large plus button.
class _BigStepper extends StatelessWidget {
  const _BigStepper(
    this.label,
    this.value, {
    required this.by,
    required this.least,
    required this.onChanged,
    this.prefix = '',
  });
  final String label;
  final int value;
  final int by;
  final int least;
  final String prefix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    Widget key(IconData icon, String says, int to) => Expanded(
      child: Press(
        onTap: to < least
            ? null
            : () {
                Buzz.tap(context);
                onChanged(to);
              },
        give: .94,
        label: says,
        child: Container(
          height: 60,
          decoration: ShapeDecoration(
            color: to < least ? h.well : h.bloomWash,
            shape: Corners.soft(20),
          ),
          child: Icon(icon, size: 30, color: to < least ? h.inkFaint : h.bloomText),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: T.label.tint(h.inkSoft)),
          const SizedBox(height: 6),
          Row(
            children: [
              key(
                Icons.remove_rounded,
                '$label, $by less',
                value - by < least && value > least ? least : value - by,
              ),
              SizedBox(
                width: 118,
                child: Center(
                  child: RollingNumber(
                    value,
                    prefix: prefix,
                    style: T.figureLarge.size(40),
                    duration: const Duration(milliseconds: 300),
                  ),
                ),
              ),
              key(Icons.add_rounded, '$label, $by more', value + by),
            ],
          ),
        ],
      ),
    );
  }
}
