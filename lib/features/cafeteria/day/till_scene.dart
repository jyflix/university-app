import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../kitchen/kitchen_life_painter.dart' show PlateSheet;
import '../kitchen/kitchen_light.dart';
import '../kitchen/ticket_art.dart';
import 'till_painter.dart';

/// The counter as a chart: stacks of plates for the dishes that sold best, and
/// the till with the takings in its window. Touch a stack and it wobbles; touch
/// the till and the drawer springs out.
class TillScene extends StatefulWidget {
  const TillScene({
    super.key,
    required this.sold,
    required this.takings,
    required this.clear,
    required this.hour,
    required this.picked,
    required this.onPick,
  });
  final List<(Dish, int)> sold;
  final int takings;
  final double clear;
  final double hour;
  final int picked;
  final ValueChanged<int> onPick;

  @override
  State<TillScene> createState() => _TillSceneState();
}

class _TillSceneState extends State<TillScene> with TickerProviderStateMixin {
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _drawer = AnimationController.unbounded(vsync: this);
  late final Ticker _shake = createTicker((at) {
    _wobble.value = at.inMicroseconds / 1e6;
    if (_wobble.value > 1.6) _shake.stop();
  });
  final _wobble = ValueNotifier<double>(9);
  final _ink = TicketInk();
  final _plates = PlateSheet();
  bool _open = false;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _grow.value = 1 : _grow.forward();
  }

  @override
  void didUpdateWidget(TillScene old) {
    super.didUpdateWidget(old);
    if (old.picked != widget.picked && !context.calm) {
      if (_shake.isActive) _shake.stop();
      _shake.start();
    }
  }

  @override
  void dispose() {
    _grow.dispose();
    _drawer.dispose();
    _shake.dispose();
    _wobble.dispose();
    _ink.dispose();
    _plates.dispose();
    super.dispose();
  }

  void _pull() {
    _open = !_open;
    Buzz.thud(context);
    final to = _open ? 1.0 : 0.0;
    if (context.calm) {
      _drawer.value = to;
    } else {
      _drawer.animateWith(
        SpringSimulation(
          SpringDescription.withDampingRatio(mass: 1, stiffness: 320, ratio: .5),
          _drawer.value,
          to,
          _open ? 6 : -6,
        ),
      );
    }
  }

  void _touch(Offset at, TillLayout l, {required bool tap}) {
    if (tap && l.till.inflate(8).contains(at)) return _pull();
    if (at.dx < l.till.right + 8 || l.n == 0) return;
    final i = ((at.dx - l.stack(0)) / l.pitch).round().clamp(0, l.n - 1);
    if (i == widget.picked) return;
    Buzz.tick(context);
    widget.onPick(i);
  }

  @override
  Widget build(BuildContext context) {
    final light = KitchenLight(widget.hour, dark: context.hues.dark);
    return LayoutBuilder(
      builder: (context, box) {
        final l = TillLayout(box.biggest, widget.clear, widget.sold.length);
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _touch(d.localPosition, l, tap: true),
              onHorizontalDragUpdate: (d) => _touch(d.localPosition, l, tap: false),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: TillPainter(
                    layout: l,
                    light: light,
                    sold: widget.sold,
                    takings: Fmt.rupees(widget.takings),
                    picked: widget.picked,
                    grow: _grow,
                    wobble: _wobble,
                    drawer: _drawer,
                    ink: _ink,
                    plates: _plates,
                    time: Ambient.of(context),
                  ),
                ),
              ),
            ),
            _spoken(l.till, 'The till, ${Fmt.rupees(widget.takings)}', _pull),
            for (final (i, (d, n)) in widget.sold.indexed)
              _spoken(
                Rect.fromLTRB(
                  l.stack(i) - l.pitch / 2,
                  widget.clear,
                  l.stack(i) + l.pitch / 2,
                  l.counter,
                ),
                '${d.name}, $n sold',
                () => widget.onPick(i),
                on: i == widget.picked,
              ),
          ],
        );
      },
    );
  }

  Widget _spoken(Rect at, String label, VoidCallback onTap, {bool? on}) => Positioned.fromRect(
    rect: at,
    child: IgnorePointer(
      child: Semantics(
        button: true,
        selected: on,
        label: label,
        onTap: onTap,
        child: const SizedBox.expand(),
      ),
    ),
  );
}
