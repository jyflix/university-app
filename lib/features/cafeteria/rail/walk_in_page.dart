import '../../../core/core.dart';
import '../orders.dart';
import 'token_page.dart';
import 'tray.dart';
import 'who_sheet.dart';

/// Takes the order of somebody at the counter. The cook taps the dishes as they
/// are said and they land on the tray, the money is taken, and the token prints.
class WalkInPage extends StatefulWidget {
  const WalkInPage({super.key});

  @override
  State<WalkInPage> createState() => _WalkInPageState();
}

class _WalkInPageState extends State<WalkInPage> {
  final _lines = <String, int>{}, _flying = <String, int>{};
  final _tray = GlobalKey<TrayState>(), _air = GlobalKey<PlatesInTheAirState>();
  Person? _who;

  /// Adds one more of [d]. Its plate flies to the tray from its place on the
  /// menu.
  void _add(Dish d, Offset from) {
    final n = (_lines[d.id] ?? 0) + 1;
    if (n > d.stock) {
      return say(
        context,
        'Only ${d.stock} ${dishInside(d)} left',
        icon: Icons.warning_rounded,
        paper: Paper.pink,
      );
    }
    Buzz.tap(context);
    setState(() {
      _lines[d.id] = n;
      if (!context.calm) _flying[d.id] = (_flying[d.id] ?? 0) + 1;
    });
    if (context.calm) return;
    final to = _tray.currentState!.spot(_lines.keys.toList().indexOf(d.id), _lines.length);
    _air.currentState!.toss(
      d.id,
      from: from,
      to: to,
      onLand: () => setState(() => _flying[d.id] = _flying[d.id]! - 1),
    );
  }

  void _less(Dish d) {
    Buzz.tap(context);
    final n = (_lines[d.id] ?? 0) - 1;
    setState(() => n <= 0 ? _lines.remove(d.id) : _lines[d.id] = n);
  }

  Future<void> _ask() async {
    final who = await showWhoSheet(context);
    if (who != null && mounted) setState(() => _who = who);
  }

  void _take() {
    final o = context.campus.canteen.walkIn(_who?.id ?? walkInId, _lines);
    Buzz.thud(context);
    // The next page slides in live and not as a still picture, because its
    // printer is already running.
    context.goOn(AppLink(LinkKind.order, o.id), TokenPage(o.id));
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final h = context.hues;
    final total = canteen.priceOf(_lines);
    final dangers = dangersIn(context.campus, _lines.keys, _who?.id ?? walkInId);
    final page = CampusPage(
      title: 'At the counter',
      lead: _lines.isEmpty ? 'Tap what they ask for.' : 'Tap a number to take one off.',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tray(key: _tray, lines: {..._lines}, flying: {..._flying}, onLess: _less),
          const SizedBox(height: 12),
          CampusButton(
            _lines.isEmpty ? 'Nothing on it yet' : 'Take ${Fmt.rupees(total)} and print',
            icon: Icons.print_rounded,
            onTap: _lines.isEmpty ? null : _take,
          ),
        ],
      ),
      children: [
        Press(
          onTap: _ask,
          give: .98,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                if (_who case final p?)
                  FaceAvatar.of(p, size: 48)
                else
                  const GlyphDisc(Icons.person_search_rounded, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_who?.name ?? 'No name on it', style: T.lead),
                      Text(
                        _who == null
                            ? 'They get only a number. Tap to find them.'
                            : 'They hear when it is ready',
                        style: T.small.tint(h.inkSoft),
                      ),
                    ],
                  ),
                ),
                if (_who != null)
                  RoundButton(
                    Icons.close_rounded,
                    label: 'No name',
                    onTap: () => setState(() => _who = null),
                  ),
              ],
            ),
          ),
        ),
        for (final (d, what) in dangers)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(Icons.warning_rounded, size: 20, color: h.bad),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_who!.first} is allergic to $what. ${d.name} has them.',
                    style: T.label.tint(h.bad),
                  ),
                ),
              ],
            ),
          ),
        for (final s in MenuSection.values) ...[
          SectionHead(s.label, top: 22),
          LayoutBuilder(
            builder: (context, box) {
              // Three on a phone, more where there is room.
              final across = (box.maxWidth / 126).floor().clamp(3, 6),
                  wide = (box.maxWidth - 10 * (across - 1)) / across;
              return Wrap(
                spacing: 10,
                runSpacing: 14,
                children: [
                  for (final d in canteen.inSection(s))
                    SizedBox(
                      width: wide,
                      child: _DishTile(
                        d,
                        _lines[d.id] ?? 0,
                        onAdd: (from) => _add(d, from),
                        onLess: () => _less(d),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
    return Stack(
      children: [
        page,
        Positioned.fill(child: PlatesInTheAir(key: _air)),
      ],
    );
  }
}

/// One dish to tap, with how many are on the order.
class _DishTile extends StatelessWidget {
  const _DishTile(this.d, this.n, {required this.onAdd, required this.onLess});
  final Dish d;
  final int n;

  /// Called with the middle of the plate on the screen.
  final ValueChanged<Offset> onAdd;
  final VoidCallback onLess;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Press(
          onTap: d.soldOut
              ? null
              : () {
                  final box = context.findRenderObject()! as RenderBox;
                  onAdd(box.localToGlobal(Offset(box.size.width / 2, 44)));
                },
          give: .92,
          label:
              '${d.name}, ${Fmt.rupees(d.price)}${d.soldOut ? ', sold out' : ''}${n > 0 ? ', $n on the order' : ''}',
          child: ExcludeSemantics(
            child: Column(
              children: [
                AnimatedContainer(
                  duration: context.motion(Moves.brisk),
                  curve: Moves.ease,
                  padding: const EdgeInsets.all(8),
                  decoration: ShapeDecoration(
                    color: n > 0 ? h.bloomWash : h.well.withValues(alpha: .55),
                    shape: Corners.soft(22),
                  ),
                  child: Center(child: DishPicture(d.id, size: 72, faint: d.soldOut)),
                ),
                const SizedBox(height: 6),
                Text(
                  d.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: T.small.weight(600).tint(d.soldOut ? h.inkFaint : h.ink),
                ),
                Text(
                  d.soldOut ? 'Sold out' : Fmt.rupees(d.price),
                  style: T.figureSmall.size(14).tint(h.inkSoft),
                ),
              ],
            ),
          ),
        ),
        if (n > 0)
          Positioned(
            right: -4,
            top: -6,
            child: Appear(
              from: Offset.zero,
              scale: .3,
              curve: Moves.bouncy,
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
                    child: RollingNumber(
                      n,
                      style: T.figure.tint(h.onBloom),
                      duration: const Duration(milliseconds: 260),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
