import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// The library's date stamp: a violet handle on a frame with two wheels, one
/// for the day and one for the month. The wheels start at [from], and [paint]
/// turns them on by a number of days, so every day in between rolls past.
class DateStampArt {
  DateStampArt(this.from);
  final DateTime from;
  final _words = <String, TextPainter>{};

  /// Width and height when it stands upright.
  static const size = Size(92, 98);

  /// Paints it standing at the origin, with the wheels [days] after [from].
  /// [press] pushes the handle down on its spring, 0 to 1.
  void paint(Canvas canvas, LibraryLight light, {required double days, double press = 0}) {
    canvas
      ..save()
      ..scale(.94);
    final p = Paint();
    final graphite = light.on(const Color(0xFF3A3346)),
        dark = light.on(const Color(0xFF261F31)),
        edge = light.on(const Color(0xFF6A5F7C));
    final violet = light.on(const Color(0xFF6A4BD8)),
        violetDark = light.on(const Color(0xFF4A2DB0)),
        violetLight = light.on(const Color(0xFFA48DF4));
    final down = 7 * press;
    // The handle, turned from one piece of wood.
    canvas
      ..save()
      ..translate(0, down);
    final knob = Path()
      ..moveTo(-8, -54)
      ..cubicTo(-9, -62, -6, -66, -8, -70)
      ..cubicTo(-19, -73, -20, -92, -8, -96.5)
      ..quadraticBezierTo(0, -99.5, 8, -96.5)
      ..cubicTo(20, -92, 19, -73, 8, -70)
      ..cubicTo(6, -66, 9, -62, 8, -54)
      ..close();
    canvas
      ..drawPath(knob, p..color = violet)
      ..save()
      ..clipPath(knob)
      ..drawRect(const Rect.fromLTRB(4, -100, 22, -50), p..color = violetDark)
      ..restore()
      ..drawOval(const Rect.fromLTWH(-9.5, -92, 6, 12), p..color = violetLight)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -56, 24, 6), const Radius.circular(2.5)),
        p..color = light.brass,
      )
      ..restore();
    // The bridge that holds the wheels.
    canvas
      ..drawPath(
        Path()
          ..moveTo(-22, -44)
          ..lineTo(-13, -51)
          ..lineTo(13, -51)
          ..lineTo(22, -44)
          ..close(),
        p..color = edge,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-39, -46, 78, 40), const Radius.circular(6)),
        p..color = graphite,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-39, -46, 78, 5), const Radius.circular(3)),
        p..color = edge,
      )
      ..drawRect(const Rect.fromLTWH(-36, -8, 72, 4), p..color = dark)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-37, -5, 74, 5), const Radius.circular(1.6)),
        p..color = Hues.stampInk,
      );
    // The ridged knobs at both ends that turn the wheels.
    for (final s in const [-1.0, 1.0]) {
      final r = Rect.fromCenter(center: Offset(s * 42.5, -25), width: 7, height: 24);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2.4)),
        p..color = light.brass,
      );
      p.color = light.on(const Color(0xFF8A5E1E));
      for (var i = 0; i < 5; i++) {
        final y = (i + (days * 2.4 % 1)) / 5;
        canvas.drawRect(
          Rect.fromLTWH(r.left + .8, r.top + 1.4 + y * (r.height - 4), r.width - 1.6, 1),
          p,
        );
      }
    }
    _wheel(canvas, light, const Rect.fromLTRB(-34, -39, -5, -11), days, (d) => '${d.day}');
    _wheel(
      canvas,
      light,
      const Rect.fromLTRB(-2, -39, 34, -11),
      days,
      (d) => Fmt.month(d).toUpperCase(),
    );
    canvas.restore();
  }

  void _wheel(
    Canvas canvas,
    LibraryLight light,
    Rect r,
    double days,
    String Function(DateTime) say,
  ) {
    final p = Paint()..color = light.cream;
    final face = RRect.fromRectAndRadius(r, const Radius.circular(3));
    canvas
      ..save()
      ..clipRRect(face)
      ..drawRect(r, p);
    // Neighbours with the same word share one place on the wheel, so the month
    // only moves when it ends.
    final low = days.floor(), t = days - low;
    final here = say(dayPlus(from, low)), next = say(dayPlus(from, low + 1));
    // Each date rests for a moment before the next one comes round.
    final roll = here == next ? 0.0 : Curves.easeInOutCubic.transform(t);
    for (final (text, at) in [(here, -roll), if (roll > 0) (next, 1 - roll)]) {
      final word = _word(text);
      word.paint(canvas, r.center - Offset(word.width / 2, word.height / 2 - .8 - at * r.height));
    }
    canvas
      ..drawRect(
        r,
        Paint()
          ..shader = ui.Gradient.linear(
            r.topCenter,
            r.bottomCenter,
            const [Color(0x99241C30), Color(0x00241C30), Color(0x00241C30), Color(0x77241C30)],
            const [0, .3, .74, 1],
          ),
      )
      ..restore();
  }

  TextPainter _word(String s) => _words.putIfAbsent(
    s,
    () => TextPainter(
      text: TextSpan(
        text: s,
        style: T
            .style(s.length > 2 ? 17.5 : 22, 780, width: 82, height: 1, tabular: true)
            .tint(Hues.slipInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  void dispose() {
    for (final w in _words.values) {
      w.dispose();
    }
  }
}

/// The shadow under something held [lift] units above the counter.
void paintLiftShadow(Canvas canvas, Offset at, double wide, double lift) {
  final spread = math.min(lift / 40, 1.0);
  canvas.drawOval(
    Rect.fromCenter(
      center: at + Offset(lift * .24, 1),
      width: wide * (1 + spread * .1),
      height: 12 + spread * 6,
    ),
    Paint()..color = const Color(0xFF1A0E14).withValues(alpha: .42 - spread * .2),
  );
}
