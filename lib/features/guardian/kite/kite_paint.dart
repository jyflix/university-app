import 'dart:math' as math;

import '../../../core/core.dart';
import 'kite_flight.dart';
import 'ward_day.dart';

const _cream = Color(0xFFFFF4E2);

/// A cloth bow of half-width [r], knotted at the origin. A missed class is a
/// bow with one side torn off; something still ahead is a pale one, of [cloth].
/// A [rim] keeps the pale parts apart from what is behind them.
void paintBow(
  Canvas canvas,
  double r,
  Color color,
  MarkState state, {
  Color cloth = _cream,
  Color? rim,
}) {
  final fill = switch (state) {
    MarkState.ahead || MarkState.off => cloth.withValues(alpha: state == MarkState.off ? .5 : .96),
    MarkState.missed => const Color(0xFFC9302A),
    _ => color,
  };
  final shade = Color.lerp(
    fill,
    const Color(0xFF2A1A3E),
    state == MarkState.ahead ? .13 : .24,
  )!.withValues(alpha: fill.a);
  final p = Paint();
  Path wing(double s) => Path()
    ..moveTo(0, 0)
    ..cubicTo(s * r * .3, -r * .62, s * r * .95, -r * .8, s * r, -r * .52)
    ..quadraticBezierTo(s * r * .84, 0, s * r, r * .52)
    ..cubicTo(s * r * .95, r * .8, s * r * .3, r * .62, 0, 0)
    ..close();
  // A torn wing ends in three threads.
  Path torn(double s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s * r * .3, -r * .42)
    ..lineTo(s * r * .42, -r * .16)
    ..lineTo(s * r * .66, -r * .2)
    ..lineTo(s * r * .44, r * .08)
    ..lineTo(s * r * .56, r * .4)
    ..lineTo(s * r * .26, r * .34)
    ..close();
  final missed = state == MarkState.missed;
  final edge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..color = rim ?? const Color(0x00000000);
  if (rim != null && state == MarkState.ahead) {
    canvas.drawPath(
      Path()
        ..addPath(wing(-1), Offset.zero)
        ..addPath(wing(1), Offset.zero),
      edge..strokeWidth = r * .24,
    );
  }
  canvas
    ..drawPath(wing(-1), p..color = fill)
    ..drawPath(missed ? torn(1) : wing(1), p..color = shade)
    ..drawPath(
      Path()
        ..moveTo(-r * .2, -r * .1)
        ..quadraticBezierTo(-r * .62, -r * .42, -r * .84, -r * .32)
        ..quadraticBezierTo(-r * .6, -r * .2, -r * .2, -r * .1),
      p..color = Color.lerp(fill, _cream, .5)!.withValues(alpha: fill.a),
    )
    ..drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * .5, height: r * .72),
      p
        ..color = Color.lerp(
          fill,
          const Color(0xFF2A1A3E),
          state == MarkState.ahead ? .28 : .4,
        )!.withValues(alpha: math.max(fill.a, .8)),
    );
  if (state == MarkState.now) {
    if (rim != null) canvas.drawCircle(Offset.zero, r * 1.38, edge..strokeWidth = r * .36);
    canvas.drawCircle(
      Offset.zero,
      r * 1.38,
      edge
        ..strokeWidth = r * .17
        ..color = _cream,
    );
  }
}

/// The kite, its string and the tail that carries the day.
class KitePainter extends CustomPainter {
  KitePainter({
    required this.flight,
    required this.marks,
    required this.face,
    required this.tone,
    required this.picked,
    required this.hint,
    required this.spool,
  }) : super(repaint: flight);
  final KiteFlight flight;
  final List<DayMark> marks;
  final Face face;
  final SkyTone tone;

  /// Index of the bow being read.
  final int? picked;

  /// Shows that the kite can be pulled.
  final bool hint;

  /// Where the rest of the string is wound.
  final Offset spool;

  @override
  void paint(Canvas canvas, Size size) {
    if (flight.tail.isEmpty) return;
    _string(canvas);
    _tail(canvas);
    _kite(canvas);
    final note = flight.note;
    if (note != null) _note(canvas, Curves.easeInOut.transform(note));
    if (hint) _hint(canvas);
  }

  Path _through(List<Offset> x) {
    final p = Path()..moveTo(x.first.dx, x.first.dy);
    for (var i = 1; i < x.length - 1; i++) {
      final mid = (x[i] + x[i + 1]) / 2;
      p.quadraticBezierTo(x[i].dx, x[i].dy, mid.dx, mid.dy);
    }
    return p..lineTo(x.last.dx, x.last.dy);
  }

  void _string(Canvas canvas) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.7
      ..color = tone.ink == Colors.white
          ? _cream.withValues(alpha: .8)
          : const Color(0xFF3A2A48).withValues(alpha: .78);
    final hand = flight.string.first;
    canvas.drawPath(_through(flight.string), line);
    if (flight.down) return;
    canvas.drawPath(
      Path()
        ..moveTo(hand.dx, hand.dy)
        ..quadraticBezierTo(hand.dx + 5, (hand.dy + spool.dy) / 2 + 16, spool.dx, spool.dy),
      line..strokeWidth = 1.3,
    );
  }

  void _tail(Canvas canvas) {
    final s = .45 + .55 * flight.scale;
    canvas.drawPath(
      _through(flight.tail),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.8 * s
        ..color = tone.on(const Color(0xFFE0482E)),
    );
    for (final (i, m) in marks.indexed) {
      final (at, along) = flight.bow(i);
      // They tie themselves on one after another.
      final tied = Moves.bouncy.transform(((flight.aloft - .35 - i * .11) / .6).clamp(0, 1));
      if (tied <= 0) continue;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(along + math.pi / 2);
      if (i == picked) {
        canvas.drawCircle(Offset.zero, 16 * s, Paint()..color = _cream.withValues(alpha: .5));
      }
      paintBow(
        canvas,
        10.6 * s * tied * (i == picked ? 1.22 : 1),
        tone.on(m.color, .7),
        m.state,
        rim: const Color(0x592A1A3E),
      );
      canvas.restore();
    }
  }

  void _kite(Canvas canvas) {
    const r = KiteFlight.radius;
    canvas
      ..save()
      ..translate(flight.kite.dx, flight.kite.dy)
      ..rotate(flight.tilt)
      ..scale(flight.scale);
    Color on(int c) => tone.on(Color(c), .8);
    const top = Offset(0, -r),
        left = Offset(-r * .98, -r * .06),
        right = Offset(r * .98, -r * .06),
        foot = Offset(0, r);
    final p = Paint();
    Path cut(List<Offset> x) => Path()..addPolygon(x, true);
    // The little fin a kite sits on.
    canvas
      ..drawPath(
        cut(const [Offset(0, r * .72), Offset(-r * .27, r * 1.2), Offset(r * .27, r * 1.2)]),
        p..color = on(0xFFB3260C),
      )
      ..drawPath(
        cut(const [Offset(0, r * .72), Offset(-r * .27, r * 1.2), Offset(0, r * 1.2)]),
        p..color = on(0xFFDB3515),
      )
      ..drawPath(cut([top, left, foot, right]), p..color = on(0xFFF5B400))
      ..drawPath(cut([top, right, foot]), p..color = on(0xFFE29A00));
    // Red corners, one in the light and one out of it.
    final sail = cut([top, left, foot, right]);
    canvas
      ..save()
      ..clipPath(sail)
      ..drawCircle(left, r * .5, p..color = on(0xFFE5391C))
      ..drawCircle(right, r * .5, p..color = on(0xFFB92A12))
      ..drawCircle(top, r * .3, p..color = on(0xFFFFF4E2))
      ..drawPath(
        cut(const [Offset(0, r * .52), Offset(-r * .4, r * 1.1), Offset(r * .4, r * 1.1)]),
        p..color = on(0xFFFFF4E2),
      )
      ..restore();
    final cane = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..color = on(0xFF7A4E1E);
    canvas
      ..drawLine(top, foot, cane)
      ..drawPath(
        Path()
          ..moveTo(left.dx, left.dy)
          ..quadraticBezierTo(0, -r * 1.1, right.dx, right.dy),
        cane,
      )
      ..drawCircle(const Offset(0, r * .02), r * .43, p..color = on(0xFFFFF4E2))
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: const Offset(0, r * .02), radius: r * .385)),
      )
      ..drawColor(on(0xFFBCE3F5), BlendMode.srcOver)
      ..translate(-r * .47, -r * .47)
      ..scale(r * .94 / 100);
    paintFace(canvas, face, lids: flight.down ? 1 : 0, fine: false);
    canvas
      ..restore()
      ..restore();
  }

  /// A folded message with a flower on it, sliding along the string.
  void _note(Canvas canvas, double t) {
    final x = flight.string;
    final at = t * (x.length - 1);
    final i = math.min(at.floor(), x.length - 2);
    final o = Offset.lerp(x[i], x[i + 1], at - i)!;
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate((x[i + 1] - x[i]).direction + math.sin(t * 40) * .22)
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-13, -9, 13, 9), const Radius.circular(2.5)),
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..drawPath(
        Path()
          ..moveTo(-13, -8)
          ..lineTo(0, 2)
          ..lineTo(13, -8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFFD9CFE6),
      );
    canvas.translate(0, 1);
    paintBlossom(canvas, 5.5, Flowers.amaltas);
    canvas.restore();
  }

  void _hint(Canvas canvas) {
    final wave = .5 + .5 * math.sin(flight.time.value * 2.6);
    final o =
        flight.kite +
        Offset(
          -KiteFlight.radius * flight.scale * .5,
          KiteFlight.radius * flight.scale * 1.22 + wave * 6,
        );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = tone.ink.withValues(alpha: .35 + .5 * wave);
    for (final dy in const [0.0, 8.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(o.dx - 7, o.dy + dy)
          ..lineTo(o.dx, o.dy + dy + 6)
          ..lineTo(o.dx + 7, o.dy + dy),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(KitePainter old) =>
      old.marks != marks || old.tone != tone || old.picked != picked || old.hint != hint;
}
