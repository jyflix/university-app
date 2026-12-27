import 'dart:math' as math;

import '../../../../core/core.dart';

/// The parts of a brown office envelope with a wax seal, painted separately so
/// a letter can lie between its back and its pocket.
abstract final class Envelope {
  static const kraft = Color(0xFFE3B878),
      shade = Color(0xFFCE9C58),
      light = Color(0xFFF0CB92),
      inside = Color(0xFF7E241B);
  static const wax = Color(0xFFB4170F);

  /// Width divided by height.
  static const ratio = 1.62;

  /// How far down the closed flap reaches, as a share of the height.
  static const reach = .6;

  static const _relief = BlossomSpec(
    petals: 5,
    width: .46,
    belly: .7,
    claw: .8,
    ruffle: .055,
    crown: 1.06,
    crownWidth: .86,
    core: .1, //
    edge: Color(0xFFD9402F),
    base: Color(0xFFBE1C12),
    vein: Color(0x66600A05),
    coreColor: Color(0xFF7F0E08),
  );

  static Color _lit(Color c, bool dark) => dark ? Color.lerp(c, const Color(0xFF1A1230), .16)! : c;

  /// The back wall with its shadow. It is painted first, below the letter.
  static void back(Canvas canvas, Size size, {required bool dark}) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7));
    canvas
      ..drawRRect(
        r.shift(const Offset(0, 9)),
        Paint()
          ..color = const Color(0xFF1C0A10).withValues(alpha: .26)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
      )
      ..drawRRect(r, Paint()..color = _lit(inside, dark));
  }

  /// The front, made of three folds. It is painted over the letter, which shows
  /// above the notch in the middle.
  static void pocket(Canvas canvas, Size size, {required bool dark}) {
    final w = size.width, h = size.height;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)));
    for (final s in const [0.0, 1.0]) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(w * s, 0),
          Offset(w * (.5 + (s - .5) * .04), h * .6),
          Offset(w * s, h),
        ], true),
        Paint()..color = _lit(s == 0 ? kraft : shade, dark),
      );
    }
    final fold = Path()
      ..moveTo(0, h)
      ..lineTo(w * .45, h * .53)
      ..quadraticBezierTo(w * .5, h * .48, w * .55, h * .53)
      ..lineTo(w, h)
      ..close();
    canvas
      ..drawPath(
        fold.shift(const Offset(0, -2)),
        Paint()
          ..color = const Color(0xFF4A2A08).withValues(alpha: .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawPath(fold, Paint()..color = _lit(light, dark))
      ..restore();
  }

  /// The flap, turned over its hinge: [open] is 0 when it is closed and 1 when it
  /// points straight up. The light on it changes on the way, and past half way
  /// its lining shows.
  static void flap(Canvas canvas, Size size, double open, {required bool dark}) {
    final w = size.width, h = size.height;
    final a = open * math.pi;
    // Coming towards the eye makes the tip look larger and lower.
    final near = 1 + math.sin(a) * .22;
    final tip = h * reach * math.cos(a) * near;
    final spread = w * .05 * math.sin(a);
    final shape = Path()
      ..moveTo(3 - spread, 0)
      ..lineTo(w * .45, tip * .9)
      ..quadraticBezierTo(w * .5, tip * 1.04, w * .55, tip * .9)
      ..lineTo(w - 3 + spread, 0)
      ..close();
    if (open < .5) {
      canvas.drawPath(
        shape.shift(Offset(0, 3 + 12 * math.sin(a))),
        Paint()
          ..color = const Color(0xFF4A2A08).withValues(alpha: .34 - open * .3)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 + 9 * open),
      );
      canvas.drawPath(
        shape,
        Paint()
          ..color = Color.lerp(
            _lit(const Color(0xFFEBC385), dark),
            const Color(0xFF6A4216),
            math.sin(a) * .34,
          )!,
      );
      return;
    }
    canvas.drawPath(
      shape,
      Paint()
        ..color = Color.lerp(
          _lit(const Color(0xFFA5352A), dark),
          const Color(0xFF3A0C08),
          math.sin(a) * .5,
        )!,
    );
    // A patterned lining, like the good envelopes.
    canvas
      ..save()
      ..clipPath(shape);
    final dot = Paint()..color = const Color(0xFFE98B6A).withValues(alpha: .4);
    for (var i = 0; i < 9; i++) {
      for (var j = 0; j < 5; j++) {
        canvas.drawCircle(Offset(w * (i + (j.isOdd ? .5 : 0)) / 8, tip * (j + .4) / 5), 2.4, dot);
      }
    }
    canvas.restore();
  }

  /// The wax seal with the university flower pressed into it. As [broken] goes
  /// from 0 to 1, it cracks in two and the halves fall.
  static void seal(Canvas canvas, Offset at, double r, {double broken = 0}) {
    final blob = Path();
    for (var i = 0; i <= 48; i++) {
      final a = i / 48 * 2 * math.pi;
      final d =
          r * (1 + .05 * math.sin(a * 3 + .6) + .035 * math.sin(a * 5 + 2) + .02 * math.sin(a * 9));
      final p = Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? blob.moveTo(p.dx, p.dy) : blob.lineTo(p.dx, p.dy);
    }
    blob.close();
    void half(double s) {
      canvas.save();
      if (broken > 0) {
        canvas
          ..translate(at.dx + s * r * .5 * broken, at.dy + r * 7 * broken * broken)
          ..rotate(s * broken * .9);
        final crack = [
          Offset(0, -r * 1.3),
          Offset(r * .13, -r * .55),
          Offset(-r * .1, -r * .12),
          Offset(r * .1, r * .36),
          Offset(-r * .04, r * 1.3),
        ];
        canvas.clipPath(
          Path()..addPolygon([
            ...crack,
            Offset(s * r * 1.4, r * 1.3),
            Offset(s * r * 1.4, -r * 1.3),
          ], true),
        );
      } else {
        canvas.translate(at.dx, at.dy);
      }
      canvas
        ..drawPath(
          blob.shift(Offset(0, r * .1)),
          Paint()
            ..color = const Color(0xFF3A0502).withValues(alpha: .4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        )
        ..drawPath(blob, Paint()..color = wax)
        ..drawCircle(Offset.zero, r * .8, Paint()..color = const Color(0xFF95100A))
        ..drawCircle(Offset(0, r * .03), r * .77, Paint()..color = const Color(0xFFA9150D));
      paintBlossom(canvas, r * .68, _relief);
      canvas
        ..drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * .9),
          -2.7,
          1.1,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .06
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFF08A78).withValues(alpha: .8),
        )
        ..restore();
    }

    if (broken <= 0) return half(0);
    half(-1);
    half(1);
  }

  /// The middle of the seal on an envelope of [size]: near the tip of the flap.
  static Offset sealAt(Size size) => Offset(size.width / 2, size.height * reach * .93);
}

/// A closed envelope lying on the page. It gives a small shake now and then,
/// as if it could not wait either.
class SealedEnvelope extends StatelessWidget {
  const SealedEnvelope({super.key});

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.9,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _SealedPainter(Ambient.of(context), context.hues.dark, still: context.calm),
      ),
    ),
  );
}

class _SealedPainter extends CustomPainter {
  _SealedPainter(this.time, this.dark, {required this.still}) : super(repaint: time);
  final ValueNotifier<double> time;
  final bool dark;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final beat = time.value % 5.2;
    final shake = still || beat > .7
        ? 0.0
        : math.sin(beat / .7 * math.pi * 6) * (1 - beat / .7) * .012;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.022 + shake)
      ..translate(-size.width / 2, -size.height / 2);
    Envelope.back(canvas, size, dark: dark);
    Envelope.pocket(canvas, size, dark: dark);
    Envelope.flap(canvas, size, 0, dark: dark);
    Envelope.seal(canvas, Envelope.sealAt(size), size.height * .185);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SealedPainter old) =>
      old.dark != dark || old.still != still || old.time != time;
}
