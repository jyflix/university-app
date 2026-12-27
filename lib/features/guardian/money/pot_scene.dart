import '../../../core/core.dart';
import 'pot_paint.dart';
import 'pot_sim.dart';

/// Money dropped into the pot and not sent yet.
class PotFill extends ChangeNotifier {
  int _sum = 0;
  int _on = 0;
  int get sum => _sum;

  /// The most that goes in at once, as with a real transfer.
  static const most = 5000;

  /// Counts a coin or note of [worth] rupees towards [most] as soon as it is
  /// picked up. Returns false when that would be too much.
  bool take(int worth) {
    if (_on + worth > most) return false;
    _on += worth;
    return true;
  }

  void untake(int worth) => _on -= worth;

  void land(int worth) {
    _sum += worth;
    notifyListeners();
  }

  /// Takes out what lies in the pot. A coin or note in the air still counts, for
  /// it lands in the next sum.
  void empty() {
    _on -= _sum;
    _sum = 0;
    notifyListeners();
  }
}

/// The clay pot in its niche. Coins and notes are dragged into the slot, or
/// tapped to jump in.
class PotScene extends StatefulWidget {
  const PotScene({super.key, required this.fill, required this.hour, required this.top});
  final PotFill fill;
  final double hour;

  /// Where the niche may begin, below any bar.
  final double top;

  @override
  State<PotScene> createState() => _PotSceneState();
}

class _PotSceneState extends State<PotScene> with SingleTickerProviderStateMixin {
  late final _sim = PotSim(this, onLand: _landed);
  Offset _from = Offset.zero;
  int? _worth;
  bool _moved = false;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    widget.fill.addListener(_filled);
  }

  @override
  void dispose() {
    widget.fill.removeListener(_filled);
    _sim.dispose();
    super.dispose();
  }

  int _before = 0;

  /// The pot rocks when it was emptied, whether the money was sent or taken out.
  void _filled() {
    final sum = widget.fill.sum;
    if (sum == 0 && _before > 0 && !context.calm) _sim.shake();
    _before = sum;
    setState(() {});
  }

  void _landed(int worth) {
    isNote(worth) ? Buzz.tap(context) : Buzz.thud(context);
    widget.fill.land(worth);
  }

  bool _take(int worth) {
    if (widget.fill.take(worth)) return true;
    say(
      context,
      'That is ${Fmt.rupees(PotFill.most)}, the most for one go. Send it first.',
      icon: Icons.savings_rounded,
    );
    return false;
  }

  void _add(int worth) {
    if (!_take(worth)) return;
    context.calm ? _landed(worth) : _sim.toss(worth);
  }

  int? _under(Offset at) => purse.where((w) => _sim.plan.reach(w).contains(at)).firstOrNull;

  void _start(Offset at) {
    final worth = _under(at);
    if (worth == null || !_take(worth)) return;
    Buzz.tick(context);
    _worth = worth;
    _from = at;
    _moved = _over = false;
    _sim.grab(worth, at);
  }

  void _move(DragUpdateDetails d) {
    if (_worth == null) return;
    if ((d.localPosition - _from).distance > 9) _moved = true;
    _sim.drag(d.localPosition);
    if (_sim.over != _over) {
      _over = _sim.over;
      Buzz.tick(context);
    }
  }

  void _end(Offset speed) {
    final worth = _worth;
    if (worth == null) return;
    _worth = null;
    final going = _sim.letGo(speed, tapped: !_moved);
    if (!going) widget.fill.untake(worth);
    if (going && context.calm) {
      _sim.clear();
      _landed(worth);
    } else if (context.calm) {
      _sim.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final light = RoomLight(widget.hour, dim: context.hues.dark ? .24 : 0);
    return LayoutBuilder(
      builder: (context, box) {
        final plan = PotPlan(box.biggest, top: widget.top);
        _sim.plan = plan;
        return EagerDrag(
          catches: (at) => _under(at) != null,
          onStart: _start,
          onMove: _move,
          onEnd: _end,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: NichePainter(plan, light, Ambient.of(context))),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: PotPainter(
                    _sim,
                    plan: plan,
                    light: light,
                    waiting: widget.fill.sum,
                    scaler: MediaQuery.textScalerOf(context),
                  ),
                ),
              ),
              for (final worth in purse)
                Positioned.fromRect(
                  rect: plan.reach(worth),
                  child: Semantics(
                    button: true,
                    label: 'Put ${Fmt.rupees(worth)} in the pot',
                    onTap: () => _add(worth),
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
