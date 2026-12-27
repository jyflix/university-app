import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import '../jar/jar_plan.dart';
import '../jar/nudge.dart';
import 'cash_count.dart';
import 'note_art.dart';

/// Six piles of notes on the counter. Push a pile up to riffle notes onto it,
/// down to take them off; a flick keeps riffling. A tap adds one.
class CashPiles extends StatefulWidget {
  const CashPiles({super.key, required this.count, required this.clear, required this.behind});
  final CashCount count;

  /// Shown on the wall behind the money: the bill that is being paid.
  final Widget behind;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  @override
  State<CashPiles> createState() => _CashPilesState();
}

class _CashPilesState extends State<CashPiles> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// The value of the pile under the finger, or of the one that still runs after
  /// a flick.
  int? _on;
  double _travel = 0;
  bool _moved = false;
  FrictionSimulation? _run;
  double _ran = 0, _runFor = 0;

  /// How far the top note of each pile still has to fall, 0 to 1.
  final _fall = {for (final v in CashCount.values) v: 0.0};
  final _frame = ValueNotifier<int>(0);

  /// How many pixels the finger moves for one note.
  static const _notch = 9.0;

  @override
  void initState() {
    super.initState();
    widget.count.addListener(_changed);
  }

  @override
  void dispose() {
    widget.count.removeListener(_changed);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _changed() => _frame.value++;

  void _wake() {
    if (_ticker.isActive || context.calm) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    if (_run case final run?) {
      _runFor += dt;
      final at = run.x(_runFor);
      _riffle(at - _ran, flick: true);
      _ran = at;
      // A flick stops by itself once the money is right.
      if (run.isDone(_runFor) || (run.dx(0) > 0 && widget.count.enough)) _run = null;
    }
    var busy = _run != null;
    for (final v in CashCount.values) {
      if (_fall[v]! <= 0) continue;
      _fall[v] = math.max(0, _fall[v]! - dt * 7);
      busy = true;
    }
    _frame.value++;
    if (!busy) _ticker.stop();
  }

  void _add(int value, int n) {
    if (widget.count.add(value, n) == 0) return;
    Buzz.tick(context);
    if (n > 0 && !context.calm) {
      _fall[value] = 1;
      _wake();
    }
  }

  void _riffle(double up, {bool flick = false}) {
    _travel += up;
    var n = (_travel / _notch).truncate();
    if (n == 0 || _on == null) return;
    _travel -= n * _notch;
    if (flick && n > 0) n = math.min(n, math.max(0, (widget.count.short / _on!).ceil()));
    if (n != 0) _add(_on!, n);
  }

  int _under(Offset at, _Table table) =>
      CashCount.values[(at.dx / table.slot).floor().clamp(0, CashCount.values.length - 1)];

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final light = OfficeLight(now.hour + now.minute / 60, dark: context.hues.dark);
    return LayoutBuilder(
      builder: (context, box) {
        final table = _Table(box.biggest, widget.clear);
        return EagerDrag(
          catches: (at) => at.dy > widget.clear,
          onStart: (at) {
            _run = null;
            _on = _under(at, table);
            _travel = 0;
            _moved = false;
          },
          onMove: (d) {
            // Faster fingers take more at a time, as with real money.
            final fast = 1 + (math.max(0, d.delta.dy.abs() - 8) / 10).clamp(0, 2.5);
            if (d.delta.dy != 0) _moved = true;
            _riffle(-d.delta.dy * fast);
          },
          onEnd: (speed) {
            if (!_moved) {
              _add(_on!, 1);
            } else if (speed.dy.abs() > 260 && !context.calm) {
              _run = FrictionSimulation(.02, 0, -speed.dy * .9);
              _ran = _runFor = 0;
              _wake();
            }
          },
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _CounterPainter(table, light))),
              widget.behind,
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _PilesPainter(widget.count, _fall, table, light, _frame),
                  ),
                ),
              ),
              if (widget.count.total == 0 && !context.calm)
                for (var i = 0; i < 2; i++)
                  Positioned(
                    left: table.slot * (i + .5) - 11,
                    top: table.front - table.deep - 26,
                    child: Nudge(way: const Offset(0, -1), color: light.cream),
                  ),
              for (final (i, v) in CashCount.values.indexed)
                Positioned(
                  left: table.slot * i,
                  top: widget.clear,
                  width: table.slot,
                  bottom: 0,
                  child: ListenableBuilder(
                    listenable: widget.count,
                    builder: (_, _) => Semantics(
                      slider: true,
                      label: '${Fmt.rupees(v)} notes',
                      value: '${widget.count.of(v)}',
                      increasedValue: '${widget.count.of(v) + 1}',
                      decreasedValue: '${math.max(0, widget.count.of(v) - 1)}',
                      onIncrease: () => _add(v, 1),
                      onDecrease: () => _add(v, -1),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Table {
  _Table(this.size, this.clear);
  final Size size;
  final double clear;

  double get slot => size.width / CashCount.values.length;
  double get wide => slot * .8;
  double get deep => wide * .44;

  /// The line on which the front of every pile stands, from the top.
  double get front => size.height - 44;
  double get counter => front - deep - 12;

  /// The height of a pile of [n] notes. Tall piles are squeezed, so that four
  /// hundred notes still fit.
  double rise(int n) => (front - deep - clear - 34) * (1 - math.exp(-n / 34));
}

/// The wall and the counter, without the money.
class _CounterPainter extends CustomPainter {
  _CounterPainter(this.table, this.light);
  final _Table table;
  final OfficeLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light.wall);
    _shelf(canvas, size);
    canvas
      ..drawRect(
        Rect.fromLTRB(0, table.counter - 22, size.width, table.counter),
        p..color = light.wallDeep,
      )
      ..drawRect(
        Rect.fromLTRB(0, table.counter - 26, size.width, table.counter - 22),
        p..color = Color.lerp(light.wall, light.cream, .16)!,
      )
      ..drawRect(Rect.fromLTRB(0, table.counter, size.width, size.height), p..color = light.wood)
      ..drawRect(
        Rect.fromLTRB(0, table.counter, size.width, table.counter + 3),
        p..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(0, size.height - 16, size.width, size.height - 12),
        p..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(0, size.height - 12, size.width, size.height),
        p..color = light.woodDark,
      );
  }

  /// The ledgers of other years, in the half dark behind the money.
  void _shelf(Canvas canvas, Size size) {
    final foot = table.clear + (table.counter - 26 - table.clear) * .74,
        high = math.min(62.0, foot - table.clear - 10),
        wide = size.width * .53;
    if (high < 24) return;
    final p = Paint();
    Color faint(int argb, [double by = .3]) => Color.lerp(light.wall, light.on(Color(argb)), by)!;
    var x = 18.0;
    final d = Dice(31);
    for (var i = 0; x < wide - 34; i++) {
      final w = 11 + d.unit() * 9, h = high * (.7 + d.unit() * .3);
      // Every sixth leans against the others.
      final leans = i % 6 == 5;
      canvas
        ..save()
        ..translate(x, foot)
        ..rotate(leans ? -.2 : 0)
        ..drawRRect(
          RRect.fromLTRBR(0, -h, w, 0, const Radius.circular(1.5)),
          p
            ..color = faint(
              const [0xFFE05A2B, 0xFF2F6DA8, 0xFFE9B949, 0xFF1E7A6C, 0xFFFFF4E2][d.next(5)],
            ),
        )
        ..drawRect(
          Rect.fromLTRB(2.6, -h * .78, w - 2.6, -h * .62),
          p..color = faint(0xFFFFF4E2, .4),
        )
        ..drawRect(Rect.fromLTRB(0, -h * .18, w, -h * .14), p..color = faint(0xFF241C30, .3))
        ..restore();
      x += w + (leans ? 12 : 1.6);
    }
    canvas
      ..drawRect(Rect.fromLTRB(0, foot, wide, foot + 6), p..color = faint(0xFFC87A45, .5))
      ..drawRect(Rect.fromLTRB(0, foot + 6, wide - 4, foot + 9), p..color = light.wallDeep);
  }

  @override
  bool shouldRepaint(_CounterPainter old) =>
      old.light != light || old.table.size != table.size || old.table.clear != table.clear;
}

class _PilesPainter extends CustomPainter {
  _PilesPainter(this.count, this.fall, this.table, this.light, Listenable frame)
    : super(repaint: frame);
  final CashCount count;
  final Map<int, double> fall;
  final _Table table;
  final OfficeLight light;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, v) in CashCount.values.indexed) {
      _pile(canvas, table.slot * (i + .5), v);
    }
  }

  void _pile(Canvas canvas, double x, int value) {
    final n = count.of(value), w = table.wide, d = table.deep;
    final h = table.rise(n), drop = fall[value]!;
    final color = noteColor(value);
    final p = Paint();
    canvas
      ..save()
      ..translate(x, table.front);
    if (n > 0) {
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(-w / 2 + 3, 2),
            Offset(w / 2 + 9, 2),
            Offset(w / 2 + 5, -d * .8),
            Offset(w / 2, -d),
          ], true),
          p..color = light.woodDark.withValues(alpha: .5),
        )
        ..drawRect(
          Rect.fromLTRB(-w / 2, -h, w / 2, 0),
          p..color = light.on(Color.lerp(color, const Color(0xFFFFFFFF), .5)!),
        );
      // The edges of the notes.
      final edge = Paint()
        ..strokeWidth = 1.1
        ..color = light.on(Color.lerp(color, const Color(0xFF2A1A3E), .28)!);
      final lines = math.min(n - 1, (h / 3.2).floor());
      final d2 = Dice(value);
      for (var i = 1; i <= lines; i++) {
        final y = -h * i / (lines + 1);
        canvas.drawLine(Offset(-w / 2 + d2.unit() * 5, y), Offset(w / 2 - d2.unit() * 5, y), edge);
      }
    }
    _top(canvas, -h, value, ghost: n == 0);
    if (n > 0 && drop > 0) _top(canvas, -h - 26 * drop, value, slip: drop);
    canvas.restore();
    if (n > 0) {
      // How many, on a tag in front of the pile.
      final text = TextPainter(
        text: TextSpan(text: '$n', style: T.figureSmall.size(15.5).weight(740).tint(Hues.slipInk)),
        textDirection: TextDirection.ltr,
      )..layout();
      final tag = Rect.fromCenter(
        center: Offset(x, table.front + 11),
        width: text.width + 14,
        height: 19,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(tag, const Radius.circular(5)),
        p..color = light.cream,
      );
      text
        ..paint(canvas, Offset(x - text.width / 2, tag.center.dy - text.height / 2))
        ..dispose();
    }
  }

  /// The uppermost note, leaning away from us.
  void _top(Canvas canvas, double y, int value, {bool ghost = false, double slip = 0}) {
    final w = table.wide, d = table.deep;
    canvas
      ..save()
      ..translate(slip * 5, y - d)
      ..rotate(slip * .07)
      // A lean to the right stands in for depth.
      ..transform((Matrix4.identity()..setEntry(0, 1, -.16)).storage)
      ..translate(-w / 2 + d * .1, 0);
    if (ghost) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, d), const Radius.circular(3)),
        Paint()..color = light.woodDark.withValues(alpha: .34),
      );
      final text = TextPainter(
        text: TextSpan(text: '$value', style: T.figureSmall.size(16).weight(720).tint(light.cream)),
        textDirection: TextDirection.ltr,
      )..layout();
      text
        ..paint(canvas, Offset((w - text.width) / 2, (d - text.height) / 2))
        ..dispose();
    } else {
      paintNote(canvas, Size(w, d), value, light.on);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PilesPainter old) =>
      old.light != light ||
      old.table.size != table.size ||
      old.table.clear != table.clear ||
      old.count != count;
}
