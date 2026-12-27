import 'dart:async';

import '../../../core/core.dart';
import 'counter_painter.dart';
import 'jar_painter.dart';
import 'jar_plan.dart';
import 'liquid.dart';
import 'nudge.dart';

/// The counter of the accounts office. The jar holds this term's fees: it can
/// be pushed about, and every payment falls in as a coin. The spike, the
/// calculator and the till can be tapped, and call [onSpike], [onCalculator]
/// and [onTill].
class JarScene extends StatefulWidget {
  const JarScene({
    super.key,
    required this.clear,
    required this.onSpike,
    required this.onCalculator,
    required this.onTill,
  });

  /// Where the headline ends, in pixels from the top.
  final double clear;
  final VoidCallback onSpike;
  final VoidCallback onCalculator;
  final VoidCallback onTill;

  @override
  State<JarScene> createState() => _JarSceneState();
}

class _JarSceneState extends State<JarScene> with TickerProviderStateMixin {
  late final Liquid _liquid;

  /// The signed roll of the day drops onto the spike. It waits until this page
  /// is in sight again.
  late final _landing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
    value: 1,
  );
  Timer? _drops;
  int? _rolls;
  JarWords? _words;
  String _said = '';
  Set<String> _paid = const {};
  double _from = 0;

  /// Whether to show that the jar can be pushed. False after the first push.
  bool _hint = true;

  /// Payments younger than this still fall in as coins when the page opens.
  /// Older ones lie in the jar already.
  static const _fresh = Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    final finance = context.campus.finance;
    final now = context.campus.clock.now;
    final today = [
      for (final i in finance.paid)
        if (sameDay(i.paidAt!, now)) i,
    ];
    final fresh = [
      for (final i in today)
        if (!i.paidAt!.isAfter(now) && now.difference(i.paidAt!) < _fresh) i,
    ];
    _paid = {for (final i in finance.paid) i.id};
    final before = finance.billed == 0
        ? 0.0
        : (finance.collected - fresh.fold(0, (s, i) => s + i.amount)) / finance.billed;
    _liquid = Liquid(this, share: before, onSplash: () => Buzz.thud(context))
      ..lay(today.length - fresh.length);
    if (fresh.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _drop(fresh.length) : null);
    }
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
    final rolls = finance.rollsToday.length;
    if (rolls > (_rolls ?? rolls) && !context.calm) _landing.value = 0;
    _rolls = rolls;
    // The roll waits until the page on top of this one has gone.
    if (_landing.value == 0 &&
        !(_drops?.isActive ?? false) &&
        TickerMode.valuesOf(context).enabled) {
      _drops = Timer(
        const Duration(milliseconds: 160),
        () => _landing.forward().whenComplete(() => mounted ? Buzz.thud(context) : null),
      );
    }
  }

  @override
  void dispose() {
    _drops?.cancel();
    _landing.dispose();
    _liquid.dispose();
    _words?.dispose();
    super.dispose();
  }

  void _start(DragStartDetails d) {
    _from = d.localPosition.dx - _liquid.shift;
    Buzz.tick(context);
    if (_hint) setState(() => _hint = false);
    _liquid.grab();
  }

  void _end() => _liquid.letGo(calm: context.calm);

  void _rock() {
    if (!context.calm) _liquid.rock();
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceStore>();
    final now = context.watchNow();
    final light = OfficeLight(now.hour + now.minute / 60, dark: context.hues.dark);
    final full = Fmt.rupeesShort(finance.billed),
        share = '${Fmt.percent(finance.collectedShare)} in';
    if (_said != '$full $share ${light.dark}') {
      _said = '$full $share ${light.dark}';
      _words?.dispose();
      _words = JarWords(
        amount: full,
        share: share,
        ink: light.cream,
        shade: light.wallDeep.withValues(alpha: .8),
      );
    }
    final today = [
          for (final i in finance.paid)
            if (sameDay(i.paidAt!, now)) i,
        ],
        receipts = today.length;
    final roll = finance.rollsToday.firstOrNull;
    final torn = roll == null ? null : today.where((i) => !i.paidAt!.isAfter(roll)).length;
    final time = Ambient.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final plan = JarPlan(box.biggest, clear: widget.clear);
        _liquid.plan = plan;
        Widget thing(Rect at, String label, VoidCallback onTap) {
          final reach = Rect.fromCenter(
            center: at.center,
            width: at.width < 48 ? 48 : at.width,
            height: at.height < 52 ? 52 : at.height,
          );
          return Positioned.fromRect(
            rect: reach,
            child: Press.builder(
              onTap: onTap,
              label: label,
              builder: (context, pressed) => SizedBox.expand(
                child: pressed == 0
                    ? null
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          color: light.cream.withValues(alpha: .34 * pressed),
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
              ),
            ),
          );
        }

        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: CounterPainter(
                    plan,
                    light,
                    time,
                    receipts: receipts,
                    torn: torn,
                    landing: _landing,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: JarPainter(_liquid, plan, light, time, words: _words!)),
              ),
            ),
            // A sideways drag pushes the jar. Up and down scrolls the page.
            Positioned.fromRect(
              rect: plan.jarBox,
              child: Semantics(
                label:
                    'The fee jar. ${Fmt.rupees(finance.collected)} of ${Fmt.rupees(finance.billed)} is in.',
                onTapHint: 'Rock it',
                onTap: _rock,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _rock,
                  onHorizontalDragStart: _start,
                  onHorizontalDragUpdate: (d) =>
                      _liquid.drag(d.localPosition.dx - _from, calm: context.calm),
                  onHorizontalDragEnd: (_) => _end(),
                  onHorizontalDragCancel: _end,
                ),
              ),
            ),
            if (_hint && !context.calm)
              for (final s in const [-1.0, 1.0])
                Positioned(
                  left: plan.foot.dx + s * (plan.wide / 2 + 13) - 11,
                  top: plan.foot.dy - plan.tall * .34,
                  child: Nudge(way: Offset(s, 0), color: light.cream),
                ),
            thing(
              Rect.fromLTRB(
                0,
                plan.spike.dy - plan.tall * .42,
                plan.spike.dx + 22,
                plan.spike.dy + 8,
              ),
              'Receipt spike, ${receipts == 0 ? 'empty' : Fmt.plural(receipts, 'receipt')} today${roll == null ? '' : ', and the day roll'}',
              widget.onSpike,
            ),
            thing(plan.calculator, 'Calculator. Write a new bill', widget.onCalculator),
            thing(
              plan.till.intersect(Offset.zero & plan.size),
              torn == receipts ? 'Till. See the day roll' : 'Till. Close the day',
              widget.onTill,
            ),
          ],
        );
      },
    );
  }
}
