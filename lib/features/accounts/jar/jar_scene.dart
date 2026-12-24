import '../../../core/core.dart';
import 'counter_painter.dart';
import 'jar_painter.dart';
import 'jar_plan.dart';
import 'liquid.dart';

/// The counter of the accounts office. The jar holds this term's fees: it can
/// be pushed about, and every payment falls in as a coin. The things around it
/// are ways to the rest of the desk.
class JarScene extends StatefulWidget {
  const JarScene({super.key, required this.clear, required this.onSpike, required this.onCalculator, required this.onTill});

  /// Where the headline ends.
  final double clear;
  final VoidCallback onSpike;
  final VoidCallback onCalculator;
  final VoidCallback onTill;

  @override
  State<JarScene> createState() => _JarSceneState();
}

class _JarSceneState extends State<JarScene> with SingleTickerProviderStateMixin {
  late final Liquid _liquid;
  JarWords? _words;
  String _said = '';
  Set<String> _paid = const {};
  double _from = 0;
  bool _moved = false;

  /// Hidden once the jar was pushed.
  bool _hint = true;

  /// Money that came in while nobody was looking still falls in when somebody
  /// does.
  static const _fresh = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    final finance = context.campus.finance;
    final now = context.campus.clock.now;
    final today = [for (final i in finance.paid) if (sameDay(i.paidAt!, now)) i];
    final fresh = [for (final i in today) if (!i.paidAt!.isAfter(now) && now.difference(i.paidAt!) < _fresh) i];
    _paid = {for (final i in finance.paid) i.id};
    final before = finance.billed == 0 ? 0.0 : (finance.collected - fresh.fold(0, (s, i) => s + i.amount)) / finance.billed;
    _liquid = Liquid(this, share: before, onSplash: () => Buzz.thud(context))..lay(today.length - fresh.length);
    if (fresh.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _drop(fresh.length) : null);
  }

  void _drop(int coins) {
    for (var i = 0; i < coins; i++) {
      _liquid.pay(context.campus.finance.collectedShare, calm: context.calm);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final finance = context.watch<FinanceStore>();
    final paid = {for (final i in finance.paid) i.id};
    final more = paid.difference(_paid).length;
    _paid = paid;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      more > 0 ? _drop(more) : _liquid.settleAt(finance.collectedShare, calm: context.calm);
    });
  }

  @override
  void dispose() {
    _liquid.dispose();
    _words?.dispose();
    super.dispose();
  }

  void _start(Offset at) {
    _from = at.dx - _liquid.shift;
    _moved = false;
    Buzz.tick(context);
    _liquid.grab();
  }

  void _move(DragUpdateDetails d) {
    final dx = d.localPosition.dx - _from;
    if (!_moved && dx.abs() > 8) setState(() => (_moved = true, _hint = false));
    _liquid.drag(dx, calm: context.calm);
  }

  void _end(Offset _) {
    _liquid.letGo(calm: context.calm);
    if (!_moved) _rock();
  }

  void _rock() {
    if (!context.calm) _liquid.rock();
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final now = context.watchNow();
    final light = OfficeLight(now.hour + now.minute / 60, dark: context.hues.dark);
    final full = Fmt.rupeesShort(finance.billed), share = '${Fmt.percent(finance.collectedShare)} in';
    if (_said != '$full $share ${light.dark}') {
      _said = '$full $share ${light.dark}';
      _words?.dispose();
      _words = JarWords(amount: full, share: share, ink: light.cream);
    }
    final receipts = finance.paid.where((i) => sameDay(i.paidAt!, now)).length;
    final time = Ambient.of(context);
    return LayoutBuilder(builder: (context, box) {
      final plan = JarPlan(box.biggest, clear: widget.clear);
      _liquid.plan = plan;
      Widget thing(Rect at, String label, VoidCallback onTap) {
        final reach = Rect.fromCenter(center: at.center, width: at.width < 48 ? 48 : at.width, height: at.height < 52 ? 52 : at.height);
        return Positioned.fromRect(rect: reach, child: Press(onTap: onTap, label: label, give: 1, child: const SizedBox.expand()));
      }

      return EagerDrag(
        catches: (at) => plan.jarBox.contains(at),
        onStart: _start,
        onMove: _move,
        onEnd: _end,
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: CounterPainter(plan, light, time, receipts: receipts)))),
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: JarPainter(_liquid, plan, light, time, words: _words!)))),
          Positioned.fromRect(
            rect: plan.jarBox,
            child: Semantics(
              label: 'The fee jar. ${Fmt.rupees(finance.collected)} of ${Fmt.rupees(finance.billed)} is in.',
              onTapHint: 'Rock it',
              onTap: _rock,
              child: const SizedBox.expand(),
            ),
          ),
          if (_hint && !context.calm)
            for (final s in const [-1.0, 1.0])
              Positioned(
                left: plan.foot.dx + s * (plan.wide / 2 + 13) - 11,
                top: plan.foot.dy - plan.tall * .34,
                child: ExcludeSemantics(child: IgnorePointer(child: _Nudge(right: s > 0, color: light.cream))),
              ),
          thing(Rect.fromLTRB(0, plan.spike.dy - plan.tall * .42, plan.spike.dx + 22, plan.spike.dy + 8), receipts == 0 ? 'Receipt spike, empty today' : 'Receipt spike, ${Fmt.plural(receipts, 'receipt')} today', widget.onSpike),
          thing(plan.calculator, 'Calculator. Write a new bill', widget.onCalculator),
          thing(plan.till.intersect(Offset.zero & plan.size), 'Till. Close the day', widget.onTill),
        ]),
      );
    });
  }
}

/// Says that the jar can be pushed.
class _Nudge extends StatelessWidget {
  const _Nudge({required this.right, required this.color});
  final bool right;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    return AnimatedBuilder(
      animation: time,
      builder: (_, child) {
        final wave = (time.value * .9) % 2;
        final go = wave < 1 ? Curves.easeOut.transform(wave) : 1.0;
        return Opacity(opacity: wave < 1 ? .85 - .6 * go : .25, child: Transform.translate(offset: Offset((right ? 5 : -5) * go, 0), child: child));
      },
      child: Icon(right ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, size: 22, color: color),
    );
  }
}
