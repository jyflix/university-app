import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';

/// The temperature [t], in degrees Celsius, in words: `Normal`, `Fever`.
String warmth(double t) => switch (t) {
  < 36 => 'Too cold',
  < 37.3 => 'Normal',
  < 38 => 'A little warm',
  < 39 => 'Fever',
  < 40.5 => 'High fever',
  _ => 'Dangerous',
};

/// A glass thermometer to set a temperature with, from 35 to 42 degrees Celsius.
/// The mercury follows the finger.
class Thermometer extends StatefulWidget {
  const Thermometer({super.key, required this.value, required this.onChanged});

  /// The temperature in degrees Celsius. Null while nobody has measured.
  final double? value;
  final ValueChanged<double> onChanged;

  static const low = 35.0, high = 42.0;

  @override
  State<Thermometer> createState() => _ThermometerState();
}

class _ThermometerState extends State<Thermometer> with SingleTickerProviderStateMixin {
  late final _mercury = AnimationController.unbounded(
    vsync: this,
    value: widget.value ?? Thermometer.low,
  );

  @override
  void didUpdateWidget(Thermometer old) {
    super.didUpdateWidget(old);
    final to = widget.value ?? Thermometer.low;
    if (to == (old.value ?? Thermometer.low)) return;
    if (context.calm) {
      _mercury.value = to;
    } else {
      // The spring lets the mercury follow a little late, as if it were heavy.
      _mercury.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 190, damping: 21),
          _mercury.value,
          to,
          _mercury.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _mercury.dispose();
    super.dispose();
  }

  void _set(double t) {
    final to = (t.clamp(Thermometer.low, Thermometer.high) * 10).round() / 10;
    if (to == widget.value) return;
    to == to.roundToDouble() ? Buzz.tap(context) : Buzz.tick(context);
    widget.onChanged(to);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, value = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value == null ? 'Not taken' : value.toStringAsFixed(1),
              style: T.figureLarge.tint(value == null ? h.inkFaint : h.ink),
            ),
            const SizedBox(width: 10),
            if (value != null)
              Expanded(
                child: Swap(
                  child: Text(
                    warmth(value),
                    key: ValueKey(warmth(value)),
                    style: T.lead.weight(640).tint(value >= 38 || value < 36 ? h.bad : h.inkSoft),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            final tube = _Tube(box.maxWidth);
            return Semantics(
              slider: true,
              label: 'Temperature',
              value: value == null ? 'Not taken' : '${value.toStringAsFixed(1)} degrees',
              increasedValue: '${((value ?? 36.9) + .1).toStringAsFixed(1)} degrees',
              decreasedValue: '${((value ?? 37.1) - .1).toStringAsFixed(1)} degrees',
              onIncrease: () => _set((value ?? 36.9) + .1),
              onDecrease: () => _set((value ?? 37.1) - .1),
              // Only sideways: a thumb that scrolls past must not take a temperature.
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: (d) => _set(tube.valueAt(d.localPosition.dx)),
                onHorizontalDragUpdate: (d) => _set(tube.valueAt(d.localPosition.dx)),
                child: CustomPaint(
                  size: Size(box.maxWidth, 112),
                  painter: _TubePainter(tube, _mercury, dark: h.dark, ink: h.ink),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text('Slide along the glass.', style: T.small.tint(h.inkSoft))),
            RoundButton(
              Icons.remove_rounded,
              label: 'A tenth lower',
              onTap: () => _set((value ?? 37.1) - .1),
            ),
            const SizedBox(width: 8),
            RoundButton(
              Icons.add_rounded,
              label: 'A tenth higher',
              onTap: () => _set((value ?? 36.9) + .1),
            ),
          ],
        ),
      ],
    );
  }
}

/// Where each degree lies along a thermometer of this [width].
@immutable
class _Tube {
  const _Tube(this.width);
  final double width;
  double get from => 62;
  double get to => width - 26;
  double xOf(double t) =>
      from + (to - from) * (t - Thermometer.low) / (Thermometer.high - Thermometer.low);
  double valueAt(double x) =>
      Thermometer.low + (x - from) / (to - from) * (Thermometer.high - Thermometer.low);
}

class _TubePainter extends CustomPainter {
  _TubePainter(this.tube, this.mercury, {required this.dark, required this.ink})
    : super(repaint: mercury);
  final _Tube tube;
  final Animation<double> mercury;
  final bool dark;
  final Color ink;

  static const _red = Color(0xFFE2402B);

  @override
  void paint(Canvas canvas, Size size) {
    const y = 38.0;
    final p = Paint();
    final glass = Path()
      ..moveTo(28, y - 25)
      ..cubicTo(44, y - 25, 48, y - 15, 60, y - 15)
      ..lineTo(size.width - 15, y - 15)
      ..arcToPoint(Offset(size.width - 15, y + 15), radius: const Radius.circular(15))
      ..lineTo(60, y + 15)
      ..cubicTo(48, y + 15, 44, y + 25, 28, y + 25)
      ..arcToPoint(const Offset(28, y - 25), radius: const Radius.circular(25))
      ..close();
    canvas
      ..drawPath(glass.shift(const Offset(0, 4)), p..color = const Color(0x241C1030))
      ..drawPath(glass, p..color = dark ? const Color(0xFF3A3450) : const Color(0xFFFFFFFF))
      ..drawPath(
        glass,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = dark ? const Color(0xFF7D7798) : const Color(0xFFB9CDD6),
      );
    // A red line on the glass marks fever, from 38 degrees on.
    canvas.drawRRect(
      RRect.fromLTRBR(tube.xOf(38), y + 7, tube.to + 8, y + 10, const Radius.circular(2)),
      p..color = _red.withValues(alpha: .5),
    );
    final end = tube.xOf(mercury.value.clamp(Thermometer.low - .2, Thermometer.high + .15));
    canvas
      ..drawRRect(
        RRect.fromLTRBR(26, y - 4.5, tube.to + 8, y + 4.5, const Radius.circular(4.5)),
        p..color = dark ? const Color(0xFF241F36) : const Color(0xFFE3EBEF),
      )
      ..drawRRect(
        RRect.fromLTRBR(26, y - 4.5, end, y + 4.5, const Radius.circular(4.5)),
        p..color = _red,
      )
      ..drawCircle(const Offset(28, y), 16, p..color = _red)
      ..drawCircle(const Offset(23, y - 6), 4, p..color = const Color(0x99FFFFFF))
      ..drawRRect(
        RRect.fromLTRBR(64, y - 11, size.width - 22, y - 8.4, const Radius.circular(2)),
        p..color = Color(dark ? 0x40FFFFFF : 0xCCFFFFFF),
      );
    // Marks below the glass, a number at every degree.
    for (var i = 0; i <= 70; i++) {
      final t = Thermometer.low + i / 10, x = tube.xOf(t);
      final whole = i % 10 == 0, half = i % 5 == 0;
      if (!half && size.width < 330) continue;
      canvas.drawLine(
        Offset(x, y + 22),
        Offset(x, y + (whole ? 35 : (half ? 30 : 26))),
        p
          ..strokeWidth = whole ? 2 : 1.2
          ..color = ink.withValues(alpha: whole ? .8 : .36),
      );
      if (!whole) continue;
      final near = math.max(0.0, 1 - (mercury.value - t).abs() * 2);
      final text = TextPainter(
        text: TextSpan(
          text: '${t.round()}',
          style: T.figureSmall.size(15 + 4 * near).weight(600 + 180 * near).tint(ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text
        ..paint(canvas, Offset(x - text.width / 2, y + 39))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_TubePainter old) =>
      old.tube.width != tube.width || old.dark != dark || old.ink != ink;
}
