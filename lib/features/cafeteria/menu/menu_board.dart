import '../../../core/core.dart';
import '../orders.dart';
import 'chalk.dart';
import 'dish_line.dart';
import 'dish_sheet.dart';
import 'special.dart';

/// The menu as a slate, where the cook changes what there is, what it costs and
/// how much is left. It stays dark in the light theme too.
class MenuBoard extends StatelessWidget {
  const MenuBoard({super.key});

  @override
  Widget build(BuildContext context) {
    final slate = Chalk.board(context.hues.dark);
    return Theme(
      data: campusTheme(Role.cafeteria, Brightness.dark),
      child: CampusPage(title: 'Menu', ground: slate, children: [_Slate(slate)]),
    );
  }
}

class _Slate extends StatefulWidget {
  const _Slate(this.board);
  final Color board;

  @override
  State<_Slate> createState() => _SlateState();
}

class _SlateState extends State<_Slate> {
  /// How many portions a dish had when it was marked sold out, by its id. They
  /// come back when that is undone.
  final _before = <String, int>{};

  void _soldOut(Dish d) {
    if (!d.soldOut) _before[d.id] = d.stock;
    context.campus.canteen.setStock(d.id, 0);
  }

  void _back(Dish d) => context.campus.canteen.setStock(d.id, _before[d.id] ?? 20);

  /// Sheets open over the whole app, in the app's own colours.
  BuildContext get _outside => Navigator.of(context).context;

  void _open(Dish d) => showDishSheet(
    _outside,
    d,
    onSoldOut: () => _soldOut(d),
    onBack: () => _back(d),
    onSpecial: () => pinSpecial(context, d),
  );

  static String _lead(CanteenStore canteen) {
    final out = canteen.menu.where((d) => d.soldOut).length;
    final low = canteen.menu.where((d) => !d.soldOut && d.stock <= lowStock).toList();
    return [
      if (out > 0) '$out sold out.',
      if (low.length == 1)
        'Only ${low.first.stock} ${dishInside(low.first)} left.'
      else if (low.length > 1)
        '${low.length} are running low.',
      if (out == 0 && low.isEmpty) 'Everything is on.',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final board = context.watch<BoardStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_lead(canteen), style: T.body.size(16).tint(Chalk.soft)),
        const SizedBox(height: 16),
        SpecialBox(
          specialNow(board, canteen, context.me.id, context.watchNow()),
          onPick: () => pickSpecial(_outside),
        ),
        const SizedBox(height: 16),
        Text(
          'Draw a line through a dish when it is gone. Push the number on the right to count what is left.',
          style: T.small.tint(Chalk.soft),
        ),
        for (final s in MenuSection.values) ...[
          _SectionTitle(s),
          ChalkGrain(
            board: widget.board,
            child: Column(
              children: [
                for (final (i, d) in canteen.inSection(s).indexed)
                  DishLine(
                    d,
                    key: ValueKey(d.id),
                    hint: s == MenuSection.breakfast && i == 0,
                    onOpen: () => _open(d),
                    onSoldOut: () => _soldOut(d),
                    onBack: () => _back(d),
                    onStock: (n) => canteen.setStock(d.id, n),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 30),
        const SizedBox(
          height: 48,
          child: CustomPaint(painter: ChalkTray(), size: Size.infinite),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.s);
  final MenuSection s;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 6),
    child: Semantics(
      header: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: CustomPaint(
          painter: _Underline(Chalk.of(s)),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 9, right: 18),
            child: Text(s.label, style: T.title.size(25).tint(Chalk.of(s))),
          ),
        ),
      ),
    ),
  );
}

class _Underline extends CustomPainter {
  _Underline(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => drawChalk(
    canvas,
    chalkLine(
      Offset(0, size.height - 3),
      Offset(size.width, size.height - 5),
      seed: size.width.round(),
    ),
    color,
    4,
  );

  @override
  bool shouldRepaint(_Underline old) => old.color != color;
}
