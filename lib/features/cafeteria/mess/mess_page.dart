import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import 'needs.dart';
import 'pots_painter.dart';

/// The hostel mess from the kitchen's side: how many are coming to each of the
/// next meals, and how much of every dish that takes.
class MessPage extends StatefulWidget {
  const MessPage({super.key});

  @override
  State<MessPage> createState() => _MessPageState();
}

class _MessPageState extends State<MessPage> with TickerProviderStateMixin {
  late final _fill = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _calmDown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..addListener(_settle);
  final _slosh = ValueNotifier<double>(0);
  late Meal _meal = nextSittings(context.campus.clock.now).first.meal;
  double _spare = 10;
  double _wave = 0;
  bool _begun = false;

  static const _mostSpare = 60;
  late final _level = CurvedAnimation(parent: _fill, curve: Curves.easeOutCubic);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _fill.value = 1 : _fill.forward();
  }

  @override
  void dispose() {
    _level.dispose();
    _fill.dispose();
    _calmDown.dispose();
    _slosh.dispose();
    super.dispose();
  }

  void _settle() => _slosh.value =
      _wave * math.cos(_calmDown.value * 22) * (1 - _calmDown.value) * (1 - _calmDown.value);

  void _pick(Meal m) {
    setState(() => _meal = m);
    context.calm ? _fill.value = 1 : _fill.forward(from: 0);
  }

  /// Changes how many spare plates are cooked: up is more. The food in the pots
  /// sloshes along.
  void _drag(DragUpdateDetails d) {
    final before = _spare.round();
    setState(() => _spare = (_spare - d.delta.dy / 4).clamp(0, _mostSpare).toDouble());
    if (_spare.round() != before) Buzz.tick(context);
    if (context.calm) return;
    _calmDown.stop();
    _slosh.value = _wave = (_slosh.value * .8 + (d.delta.dx - d.delta.dy) * .5).clamp(-9, 9);
  }

  void _release() => context.calm ? null : _calmDown.forward(from: 0);

  void _remind(BuildContext context, Sitting s) {
    context.campus.board.post(
      title: 'Coming to ${s.meal.label.toLowerCase()}?',
      body:
          '${listFood(foodAt(s).take(3).toList())}. Say that you eat or skip it, so the kitchen cooks the right amount.',
      byId: context.me.id,
      kind: NoticeKind.hostel,
      audience: const {Role.student},
      deed: 'See what the mess cooks',
    );
    say(context, 'It is on the notice board', icon: Icons.push_pin_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final canteen = context.watch<CanteenStore>();
    final board = context.watch<BoardStore>();
    final h = context.hues;
    final sittings = nextSittings(now);
    final s = sittings.firstWhere((s) => s.meal == _meal);
    final food = foodAt(s);
    final coming = canteen.headcount(s.meal), spare = _spare.round(), plates = coming + spare;
    final light = KitchenLight(now.hour + now.minute / 60, dark: h.dark);
    final ink = h.dark ? KitchenLight.cream : Hues.slipInk;
    final on = !startOf(s).isAfter(now);
    final when = on
        ? 'On the table until ${Fmt.time(endOf(s))}'
        : 'On the table ${Fmt.dayTimeIn(startOf(s), now)}';
    final headline = SceneTitle(
      'Cook for $plates',
      above: s.meal.label,
      below: when,
      ink: ink,
      oneLine: true,
    );
    final asked = board.notices.any(
      (n) =>
          n.byId == context.me.id &&
          n.title.startsWith('Coming to ${s.meal.label.toLowerCase()}') &&
          sameDay(n.at, now),
    );
    return ScenePage(
      title: '${s.meal.label} for $plates',
      height: 460,
      picture: 236,
      ink: ink,
      edge: SceneEdge.flat,
      headline: headline,
      scene: (context, _) {
        final clear = SceneTitle.clearOf(context, headline);
        return LayoutBuilder(
          builder: (context, box) {
            final layout = PotsLayout(box.biggest, clear, food.length);
            return Semantics(
              slider: true,
              label: 'Spare plates',
              value: '$spare',
              increasedValue: '${math.min(_mostSpare, spare + 5)}',
              decreasedValue: '${math.max(0, spare - 5)}',
              onIncrease: () => setState(() => _spare = math.min(_mostSpare, spare + 5).toDouble()),
              onDecrease: () => setState(() => _spare = math.max(0, spare - 5).toDouble()),
              child: EagerDrag(
                catches: (at) => at.dy > layout.pot(0).top && at.dy < layout.range,
                onMove: _drag,
                onEnd: (_) => _release(),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: plates.toDouble()),
                  duration: context.motion(Moves.brisk),
                  builder: (context, glide, _) => CustomPaint(
                    size: Size.infinite,
                    painter: PotsPainter(
                      layout: layout,
                      light: light,
                      food: food,
                      plates: glide,
                      fill: _level,
                      slosh: _slosh,
                      time: Ambient.of(context),
                      moved: Listenable.merge([_fill, _slosh]),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      children: [
        const SizedBox(height: 18),
        ChoiceBar<Meal>(
          options: {for (final s in sittings) s.meal: s.meal.label},
          value: _meal,
          onChanged: _pick,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$coming are coming', style: T.lead.size(18)),
                  const SizedBox(height: 2),
                  Text(
                    'Plus spare plates. You can also push the food in a pot up or down.',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Counter(
              value: spare,
              max: _mostSpare,
              what: 'spare plate',
              onChanged: (n) => setState(() => _spare = n.toDouble()),
            ),
          ],
        ),
        const SectionHead('In the pots'),
        for (final (i, name) in food.indexed)
          _PotRow(name, plates, key: ValueKey(name), last: i == food.length - 1),
        const SizedBox(height: 22),
        if (asked)
          Row(
            children: [
              Icon(Icons.push_pin_rounded, size: 20, color: h.good),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your question is on the notice board.',
                  style: T.small.weight(560).tint(h.inkSoft),
                ),
              ),
            ],
          )
        else
          CampusButton(
            'Ask the hostel who is coming',
            icon: Icons.campaign_rounded,
            tone: Tone.quiet,
            onTap: () => _remind(context, s),
          ),
      ],
    );
  }
}

/// One dish: how much to make, and how much that is a plate.
class _PotRow extends StatelessWidget {
  const _PotRow(this.name, this.plates, {super.key, required this.last});
  final String name;
  final int plates;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final need = needOf(name);
    return CampusRow(
      leading: CustomPaint(size: const Size.square(50), painter: _FoodPainter(name)),
      title: name,
      sub: need.sum,
      trailing: Text(need.say(plates), style: T.figure.size(24)),
      rule: !last,
    );
  }
}

class _FoodPainter extends CustomPainter {
  _FoodPainter(this.name);
  final String name;

  @override
  void paint(Canvas canvas, Size size) =>
      paintMessFood(canvas, name, size.center(Offset.zero), size.width / 2);

  @override
  bool shouldRepaint(_FoodPainter old) => old.name != name;
}
