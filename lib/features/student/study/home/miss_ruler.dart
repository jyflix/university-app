import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import '../course_look.dart';
import 'forecast.dart';

/// A wooden ruler with a glass cursor. Every notch is one of the next classes,
/// in its course colour. Sliding the cursor asks what happens if they are
/// missed.
class MissRuler extends StatefulWidget {
  const MissRuler({super.key, required this.forecast, required this.missed});
  final Forecast forecast;
  final ValueNotifier<double> missed;

  @override
  State<MissRuler> createState() => _MissRulerState();
}

class _MissRulerState extends State<MissRuler> with SingleTickerProviderStateMixin {
  late final _slide = AnimationController.unbounded(vsync: this)..addListener(_follow);
  bool _held = false;
  bool _learned = false;

  static const _left = 44.0, _right = 34.0;
  static const height = 62.0;

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  int get _most => widget.forecast.ahead.length;

  void _follow() {
    if (!_held) _set(_slide.value);
  }

  void _set(double v) {
    final next = v.clamp(0.0, _most.toDouble());
    if (next.round() != widget.missed.value.round()) Buzz.tick(context);
    widget.missed.value = next;
  }

  void _go(double to, [double velocity = 0]) {
    if (context.calm) return _set(to);
    _slide.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 380, damping: 30),
        widget.missed.value,
        to,
        velocity,
      ),
    );
  }

  void _grab() {
    _slide.stop();
    setState(() => _held = _learned = true);
  }

  void _release(double velocity) {
    if (!_held) return;
    setState(() => _held = false);
    _go(
      (widget.missed.value + velocity * .08).roundToDouble().clamp(0, _most.toDouble()),
      velocity,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final wide = MediaQuery.sizeOf(context).width;
    final step = (wide - _left - _right) / math.max(1, _most);
    final now = context.watchNow();
    final tones = [for (final c in widget.forecast.ahead) Hues.toneSolid(c.course.tone)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height + 10,
          child: OverflowBox(
            maxWidth: wide,
            minWidth: wide,
            alignment: Alignment.topCenter,
            child: ValueListenableBuilder<double>(
              valueListenable: widget.missed,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(wide, height + 10),
                  painter: _WoodPainter(tones, step, dark: h.dark),
                ),
              ),
              builder: (context, missed, wood) => Semantics(
                slider: true,
                label: 'If I miss the next classes',
                value: '${missed.round()}',
                increasedValue: '${math.min(_most, missed.round() + 1)}',
                decreasedValue: '${math.max(0, missed.round() - 1)}',
                onIncrease: () => _go(math.min(_most, missed.round() + 1).toDouble()),
                onDecrease: () => _go(math.max(0, missed.round() - 1).toDouble()),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (d) {
                    setState(() => _learned = true);
                    _go(
                      ((d.localPosition.dx - _left) / step).roundToDouble().clamp(
                        0,
                        _most.toDouble(),
                      ),
                    );
                  },
                  onHorizontalDragStart: (_) => _grab(),
                  onHorizontalDragUpdate: (d) => _set(widget.missed.value + d.delta.dx / step),
                  onHorizontalDragEnd: (d) => _release(d.primaryVelocity! / step),
                  onHorizontalDragCancel: () => _release(0),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      wood!,
                      Positioned(
                        left: _left + missed * step - 40,
                        top: -7,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(80, height + 12),
                            painter: _GlassPainter(
                              _held,
                              _learned || context.calm ? null : Ambient.of(context),
                              step,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ValueListenableBuilder<double>(
          valueListenable: widget.missed,
          builder: (context, v, _) {
            final n = v.round();
            final last = n == 0 ? null : widget.forecast.ahead[n - 1];
            return Row(
              children: [
                Expanded(
                  child: Text(
                    last == null
                        ? 'Slide along to miss classes. On paper only.'
                        : 'Up to ${last.course.nick} ${Fmt.dayTimeIn(last.start, now)}',
                    style: T.small.tint(h.inkSoft),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: n == 0
                      ? null
                      : Press(
                          onTap: () => _go(0),
                          give: .92,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 14),
                            child: Center(
                              child: Text('Go to all', style: T.label.tint(h.bloomText)),
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WoodPainter extends CustomPainter {
  _WoodPainter(this.tones, this.step, {required this.dark});
  final List<Color> tones;
  final double step;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const h = _MissRulerState.height, x0 = _MissRulerState._left;
    Color lit(Color c) => dark ? Color.lerp(c, const Color(0xFF1A1230), .26)! : c;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTRB(14, 0, size.width + 20, h),
      topLeft: const Radius.circular(5),
      bottomLeft: const Radius.circular(5),
    );
    canvas
      ..drawRRect(
        body.shift(const Offset(0, 6)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..save()
      ..clipRRect(body)
      ..drawRect(body.outerRect, Paint()..color = lit(const Color(0xFFE9B86C)))
      ..drawRect(
        Rect.fromLTWH(14, 0, size.width, 15),
        Paint()..color = lit(const Color(0xFFF6D090)),
      )
      ..drawRect(
        Rect.fromLTWH(14, h - 4, size.width, 4),
        Paint()..color = lit(const Color(0xFFC08D45)),
      );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = lit(const Color(0xFFC08D45)).withValues(alpha: .42);
    final d = Dice(23);
    for (var i = 0; i < 9; i++) {
      final y = 18 + d.unit() * (h - 24), x = d.unit() * size.width * .7, w = 60 + d.unit() * 160;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + w * .5, y + (d.unit() - .5) * 9, x + w, y),
        grain,
      );
    }

    const ink = Color(0xFF3A2410);
    final tick = Paint()
      ..strokeWidth = 1.2
      ..color = ink.withValues(alpha: .8);
    for (var i = 0; i <= tones.length * 5 + 6; i++) {
      final x = x0 + step * i / 5;
      final long = i % 5 == 0;
      canvas.drawLine(Offset(x, 0), Offset(x, long ? 15 : 8), tick);
    }
    for (var n = 0; n <= tones.length; n++) {
      final x = x0 + step * n;
      final p = TextPainter(
        text: TextSpan(text: '$n', style: T.figureSmall.size(15.5).weight(720).tint(ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, Offset(x - p.width / 2, 18));
      if (n == 0) continue;
      // The class this notch stands for.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - step + 2, h - 20, x - 2, h - 11),
          const Radius.circular(3),
        ),
        Paint()..color = lit(tones[n - 1]),
      );
    }
    // The hole to hang the ruler up by.
    canvas
      ..drawCircle(const Offset(26, h - 16), 4.5, Paint()..color = lit(const Color(0xFF8A5F2A)))
      ..restore();
  }

  @override
  bool shouldRepaint(_WoodPainter old) =>
      old.step != step ||
      old.dark != dark ||
      old.tones.length != tones.length ||
      Iterable<int>.generate(tones.length).any((i) => old.tones[i] != tones[i]);
}

/// The cursor of a slide rule: glass between two brass rails, with a hairline.
class _GlassPainter extends CustomPainter {
  _GlassPainter(this.held, this.hint, this.step) : super(repaint: hint);
  final bool held;

  /// The ambient clock, until the cursor has been moved once. As long as it is
  /// set, the cursor nudges itself along now and then to show that it slides.
  final ValueNotifier<double>? hint;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final beat = ((hint?.value ?? 0) % 3.2) / .9;
    final nudge = beat < 1 ? math.sin(beat * math.pi) * step * .5 : 0.0;
    final c = size.width / 2 + nudge, h = size.height;
    final glass = Rect.fromLTRB(c - 14, 4, c + 14, h - 4);
    final rail = Paint()..color = const Color(0xFF3B3350);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          glass.shift(const Offset(0, 3)).inflate(1),
          const Radius.circular(6),
        ),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: held ? .34 : .22)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, held ? 7 : 4),
      )
      ..drawRect(glass, Paint()..color = const Color(0xFFE9F7FF).withValues(alpha: .3))
      ..drawPath(
        Path()
          ..moveTo(c - 11, h * .62)
          ..lineTo(c - 11, h * .2)
          ..lineTo(c - 5, h * .2)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: .6),
      )
      ..drawLine(
        Offset(c, 6),
        Offset(c, h - 6),
        Paint()
          ..strokeWidth = 2
          ..color = const Color(0xFFD42A12),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(c - 17, 0, c + 17, 10), const Radius.circular(4)),
        rail,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(c - 17, h - 10, c + 17, h), const Radius.circular(4)),
        rail,
      )
      ..drawRect(Rect.fromLTRB(c - 13, 3, c + 13, 4.5), Paint()..color = const Color(0xFF8D84A8));
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.held != held || old.hint != hint;
}
