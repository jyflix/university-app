import 'dart:math' as math;

import '../../../core/core.dart';
import 'chalk.dart';

/// With this many portions left, or fewer, a dish is running low.
const lowStock = 15;

/// One dish on the slate. A finger drawn through it marks it as sold out, and
/// rubbing the line out puts it back on the menu. The number on the right is how
/// many portions are left, and can be pushed up or down.
class DishLine extends StatefulWidget {
  const DishLine(
    this.d, {
    super.key,
    required this.onOpen,
    required this.onSoldOut,
    required this.onBack,
    required this.onStock,
    this.hint = false,
  });
  final Dish d;
  final VoidCallback onOpen;
  final VoidCallback onSoldOut;
  final VoidCallback onBack;
  final ValueChanged<int> onStock;

  /// Draws a faint line through it, once, to show how.
  final bool hint;

  @override
  State<DishLine> createState() => _DishLineState();
}

class _DishLineState extends State<DishLine> with TickerProviderStateMixin {
  /// How far the line through the dish has been drawn, 0 to 1.
  late final _line = AnimationController(vsync: this, value: widget.d.soldOut ? 1 : 0);
  late final _dust = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    value: 1,
  );
  late bool _was = widget.d.soldOut;
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    if (widget.hint) WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  Future<void> _show() async {
    if (!mounted || context.calm || _was) return;
    await _line.animateTo(.34, duration: const Duration(milliseconds: 520), curve: Curves.easeOut);
    if (mounted && !_drawing && !widget.d.soldOut) {
      _line.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeIn);
    }
  }

  @override
  void didUpdateWidget(DishLine old) {
    super.didUpdateWidget(old);
    final out = widget.d.soldOut;
    if (out == _was) return;
    _was = out;
    if (_drawing) return;
    _finish(out);
  }

  void _finish(bool out) {
    if (context.calm) {
      _line.value = out ? 1 : 0;
      return;
    }
    _line.animateTo(
      out ? 1 : 0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
    _dust.forward(from: 0);
  }

  void _drag(double dx, double width) {
    _line.stop();
    // On a dish that is sold out, both directions rub the line out.
    _line.value += (widget.d.soldOut ? -dx.abs() : dx) / width;
  }

  void _release(double speed) {
    _drawing = false;
    final out = widget.d.soldOut;
    final now = out ? _line.value > .6 && speed.abs() < 500 : _line.value > .42 || speed > 600;
    if (now != out) {
      _was = now;
      Buzz.thud(context);
      now ? widget.onSoldOut() : widget.onBack();
    }
    _finish(now);
  }

  @override
  void dispose() {
    _line.dispose();
    _dust.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final out = d.soldOut;
    final ink = out ? Chalk.soft : Chalk.white;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - 72;
        return Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragStart: (_) => _drawing = true,
                onHorizontalDragUpdate: (u) => _drag(u.delta.dx, width),
                onHorizontalDragEnd: (u) => _release(u.primaryVelocity ?? 0),
                onHorizontalDragCancel: () => _drawing ? _release(0) : null,
                child: Press(
                  onTap: widget.onOpen,
                  give: .985,
                  hint: 'Change the price, or mark it sold out',
                  child: CustomPaint(
                    foregroundPainter: _StrikePainter(_line, _dust, seed: stableHash(d.id)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          DishPicture(d.id, size: 54, faint: out),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.style(19.5, 600, width: 92, height: 1.1).tint(ink),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    DietMark(d.diet),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        out ? 'Sold out' : '${d.minutes} min',
                                        style: T.small.tint(out ? Chalk.red : Chalk.soft),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          RollingNumber(
                            d.price,
                            prefix: '₹',
                            style: T.figure.size(26).tint(out ? Chalk.soft : Chalk.yellow),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _StockDial(d, onChanged: widget.onStock),
          ],
        );
      },
    );
  }
}

/// The number of portions left. It is pushed up and down, with a small buzz for
/// every portion.
class _StockDial extends StatefulWidget {
  const _StockDial(this.d, {required this.onChanged});
  final Dish d;
  final ValueChanged<int> onChanged;

  @override
  State<_StockDial> createState() => _StockDialState();
}

class _StockDialState extends State<_StockDial> {
  /// The number under the finger. Null while nobody touches it.
  double? _held;

  void _move(double dy) {
    final before = _held!.round();
    // Far from the start it runs faster, for a delivery of a hundred.
    final pace = 5 - 3 * ((before - widget.d.stock).abs() / 40).clamp(0, 1);
    setState(() => _held = (_held! - dy / pace).clamp(0, 300));
    if (_held!.round() != before) Buzz.tick(context);
  }

  void _drop() {
    final n = _held?.round();
    setState(() => _held = null);
    if (n != null && n != widget.d.stock) widget.onChanged(n);
  }

  @override
  Widget build(BuildContext context) {
    final held = _held != null;
    final n = _held?.round() ?? widget.d.stock;
    final color = n == 0 ? Chalk.red : (n <= lowStock ? Chalk.yellow : Chalk.white);
    return Semantics(
      slider: true,
      label: '${widget.d.name} left',
      value: '$n',
      increasedValue: '${n + 1}',
      decreasedValue: '${math.max(0, n - 1)}',
      onIncrease: () => widget.onChanged(n + 1),
      onDecrease: n == 0 ? null : () => widget.onChanged(n - 1),
      child: ExcludeSemantics(
        child: EagerDrag(
          onStart: (_) {
            Buzz.tick(context);
            setState(() => _held = widget.d.stock.toDouble());
          },
          onMove: (d) => _held == null ? null : _move(d.delta.dy),
          onEnd: (_) => _drop(),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: SizedBox(
              width: 62,
              height: 74,
              child: AnimatedScale(
                scale: held ? 1.12 : 1,
                duration: context.motion(Moves.quick),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RingPainter(
                          color.withValues(alpha: n <= lowStock || held ? 1 : .34),
                          low: n <= lowStock,
                          seed: stableHash(widget.d.id),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 3,
                      child: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 19,
                        color: held ? Chalk.white : Chalk.soft,
                      ),
                    ),
                    Positioned(
                      bottom: 3,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 19,
                        color: held ? Chalk.white : Chalk.soft,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$n', style: T.figure.size(25).tint(color)),
                        if (n <= lowStock)
                          Text(
                            n == 0 ? 'none' : 'left',
                            style: T.style(12.5, 600, width: 88, height: 1).tint(color),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The chalk line round the number. Low stock is circled twice.
class _RingPainter extends CustomPainter {
  _RingPainter(this.color, {required this.low, required this.seed});
  final Color color;
  final bool low;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = low ? 2.4 : 1.6
      ..color = color;
    for (var i = 0; i < (low ? 2 : 1); i++) {
      canvas
        ..save()
        ..translate(r.center.dx, r.center.dy)
        ..rotate((seed % 7 - 3) * .012 + i * .05)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r.width - i * 4, height: r.height - i * 2),
            const Radius.circular(20),
          ),
          p,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color || old.low != low;
}

/// The line through a dish and the dust that falls off it.
class _StrikePainter extends CustomPainter {
  _StrikePainter(this.line, this.dust, {required this.seed})
    : super(repaint: Listenable.merge([line, dust]));
  final Animation<double> line;
  final Animation<double> dust;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final t = line.value.clamp(0.0, 1.0);
    final from = Offset(4, size.height * .54),
        to = Offset(size.width - 2, size.height * (.42 + seed % 5 * .02));
    if (t > .01) {
      final path = chalkLine(from, to, seed: seed, rough: 1.6);
      final all = path.computeMetrics().first;
      drawChalk(canvas, all.extractPath(0, all.length * t), Chalk.white, 5);
    }
    final fall = dust.value;
    if (fall >= 1) return;
    final d = Dice(seed);
    final p = Paint();
    for (var i = 0; i < 34; i++) {
      final at = Offset.lerp(from, to, d.unit() * math.max(t, .3))!;
      final drift = (d.unit() - .5) * 18 * fall, pace = .5 + d.unit();
      canvas.drawCircle(
        at + Offset(drift, 74 * fall * fall * pace + 6 * fall),
        .8 + d.unit() * 1.5,
        p..color = Chalk.white.withValues(alpha: (1 - fall) * .8),
      );
    }
  }

  @override
  bool shouldRepaint(_StrikePainter old) => old.line != line || old.seed != seed;
}
