import 'dart:math' as math;

import '../../../core/core.dart';

/// The most a student can spend in a day, set like the knob of a stove. The
/// mark around the knob fills with what was spent today.
class LimitDial extends StatefulWidget {
  const LimitDial(this.studentId, {super.key});
  final String studentId;

  @override
  State<LimitDial> createState() => _LimitDialState();
}

class _LimitDialState extends State<LimitDial> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    upperBound: 1,
    value: 1,
  );

  /// Steps of ₹50 up to ₹1,000, and one more for no limit.
  static const _last = 21;
  int? _step;
  double _fromAt = 0;

  static int _toStep(int limit) => limit == 0 ? _last : (limit / 50).round().clamp(1, _last - 1);
  static int _toLimit(int step) => step == _last ? 0 : step * 50;
  static double _share(int step) => (step - 1) / (_last - 1);

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _go(int step) {
    final now = _step ?? _toStep(context.campus.wallet.dailyLimit(widget.studentId));
    if (step == now) return;
    Buzz.tick(context);
    _fromAt = _at(now);
    setState(() => _step = step);
    context.calm ? _turn.value = 1 : _turn.forward(from: 0);
  }

  double _at(int step) => _fromAt + (_share(step) - _fromAt) * Moves.spring.transform(_turn.value);

  void _save() {
    final step = _step;
    if (step == null) return;
    context.campus.wallet.setDailyLimit(widget.studentId, _toLimit(step));
    setState(() => _step = null);
  }

  void _nudge(int step) {
    _go(step.clamp(1, _last));
    _save();
  }

  void _follow(Offset at, double side) {
    final d = at - Offset(side / 2, side / 2);
    // Zero at the start of the sweep, clockwise.
    var a = math.atan2(d.dy, d.dx) - _DialPainter.start;
    while (a < 0) {
      a += math.pi * 2;
    }
    const over = math.pi * 2 - _DialPainter.sweep;
    final share = a > _DialPainter.sweep + over / 2
        ? 0.0
        : (a / _DialPainter.sweep).clamp(0.0, 1.0);
    _go(1 + (share * (_last - 1)).round());
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final wallet = context.watch<WalletStore>();
    final now = context.watchNow();
    final step = _step ?? _toStep(wallet.dailyLimit(widget.studentId));
    final limit = _toLimit(step);
    final spent = wallet.spentOn(widget.studentId, now);
    final first = context.campus.people.byId(widget.studentId).first;
    if (_step == null && !_turn.isAnimating) _fromAt = _share(step);
    final side = math.min(224.0, MediaQuery.sizeOf(context).width - Gap.page * 2 - 100);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RoundButton(
              Icons.remove_rounded,
              label: 'Lower the daily limit',
              onTap: step == 1 ? null : () => _nudge(step - 1),
            ),
            const SizedBox(width: 6),
            Semantics(
              slider: true,
              label: 'Daily limit',
              value: limit == 0 ? 'No limit' : Fmt.rupees(limit),
              increasedValue: step == _last
                  ? null
                  : (step + 1 == _last ? 'No limit' : Fmt.rupees(_toLimit(step + 1))),
              decreasedValue: step == 1 ? null : Fmt.rupees(_toLimit(step - 1)),
              onIncrease: step == _last ? null : () => _nudge(step + 1),
              onDecrease: step == 1 ? null : () => _nudge(step - 1),
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: side,
                  child: EagerDrag(
                    catches: (at) {
                      final r = (at - Offset(side / 2, side / 2)).distance;
                      return r > 34 && r < side / 2 + 6;
                    },
                    onStart: (at) => _follow(at, side),
                    onMove: (d) => _follow(d.localPosition, side),
                    onEnd: (_) => _save(),
                    child: AnimatedBuilder(
                      animation: _turn,
                      builder: (context, child) => CustomPaint(
                        painter: _DialPainter(
                          _at(step),
                          step: step,
                          spent: limit == 0 ? 0 : (spent / limit).clamp(0, 1),
                          hues: h,
                        ),
                        child: child,
                      ),
                      child: Center(
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.15,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                limit == 0 ? 'No limit' : Fmt.rupees(limit),
                                style: limit == 0
                                    ? T.heading.tint(h.onBloom)
                                    : T.figureLarge.size(35).tint(h.onBloom),
                              ),
                              if (limit > 0)
                                Text(
                                  'a day',
                                  style: T.small.weight(560).tint(h.onBloom.withValues(alpha: .8)),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            RoundButton(
              Icons.add_rounded,
              label: 'Raise the daily limit',
              onTap: step == _last ? null : () => _nudge(step + 1),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          limit == 0
              ? '$first can spend all of it in one day. ${Fmt.rupees(spent)} gone today.'
              : spent >= limit
              ? 'Today’s ${Fmt.rupees(limit)} is spent. The pot stays shut until midnight.'
              : '${spent == 0 ? 'Nothing spent today.' : '${Fmt.rupees(spent)} spent today, ${Fmt.rupees(limit - spent)} left.'} The pot stops at the limit.',
          textAlign: TextAlign.center,
          style: T.body.tint(h.inkSoft),
        ),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.at, {required this.step, required this.spent, required this.hues});
  final double at;
  final int step;
  final double spent;
  final Hues hues;

  static const start = math.pi * .75, sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    Offset on(double share, double radius) =>
        c + Offset.fromDirection(start + sweep * share, radius);
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 1; i <= _LimitDialState._last; i++) {
      final share = _LimitDialState._share(i);
      final big = i == _LimitDialState._last || i % 5 == 0 || i == 1;
      canvas.drawLine(
        on(share, r - (big ? 15 : 11)),
        on(share, r - 3),
        tick
          ..strokeWidth = big ? 3.4 : 2.2
          ..color = i <= step ? hues.bloomText : hues.inkFaint.withValues(alpha: .55),
      );
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6;
    final track = Rect.fromCircle(center: c, radius: r - 25);
    canvas.drawArc(track, start, sweep, false, ring..color = hues.well);
    if (spent > 0) {
      canvas.drawArc(
        track,
        start,
        sweep * at * spent,
        false,
        ring..color = spent >= 1 ? hues.bad : hues.bloomText,
      );
    }

    // The knob, with a grip that points at the number.
    final knob = r - 36;
    final notch = Path();
    const teeth = 28;
    for (var i = 0; i <= teeth * 4; i++) {
      final a = i / (teeth * 4) * math.pi * 2 + sweep * at;
      final d = knob - (i % 4 < 2 ? 0 : 2.6);
      final o = c + Offset.fromDirection(a, d);
      i == 0 ? notch.moveTo(o.dx, o.dy) : notch.lineTo(o.dx, o.dy);
    }
    final deep = Color.lerp(hues.bloom, const Color(0xFF3A1D10), .26)!;
    canvas
      ..drawPath(
        notch.shift(const Offset(0, 5)),
        Paint()..color = const Color(0xFF1E0F1C).withValues(alpha: hues.dark ? .5 : .2),
      )
      ..drawPath(notch, Paint()..color = deep)
      ..drawCircle(c, knob - 7, Paint()..color = hues.bloom);
    canvas.drawLine(
      on(at, knob - 4),
      on(at, knob - 19),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 6
        ..color = hues.onBloom,
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.at != at || old.step != step || old.spent != spent || old.hues != hues;
}
