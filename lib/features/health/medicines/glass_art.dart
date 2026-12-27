import 'dart:math' as math;

import '../../../core/core.dart';
import 'medicine.dart';

/// Paints one piece of [m], a tablet or a capsule for example, at the origin and
/// about [r] in radius. [seed] makes the pieces differ a little.
void paintPiece(Canvas canvas, Medicine m, double r, IndoorLight light, {int seed = 0}) {
  final p = Paint(), body = light.on(m.color), other = light.on(m.second);
  final shade = Color.lerp(body, const Color(0xFF2A1A3E), .26)!;
  switch (m.piece) {
    case Piece.tablet:
      canvas
        ..drawCircle(Offset(0, r * .14), r * .96, p..color = other)
        ..drawCircle(Offset(0, -r * .04), r * .92, p..color = body)
        ..drawRect(
          Rect.fromCenter(center: Offset(0, -r * .04), width: r * 1.2, height: r * .16),
          p..color = other,
        );
    case Piece.capsule:
      final box = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r * 2.5, height: r * 1.36),
        Radius.circular(r * .68),
      );
      canvas
        ..drawRRect(box, p..color = other)
        ..save()
        ..clipRect(Rect.fromLTRB(-r * 1.3, -r, 0, r))
        ..drawRRect(box, p..color = body)
        ..restore()
        ..drawRRect(
          RRect.fromLTRBR(-r * .7, -r * .36, r * .7, -r * .16, Radius.circular(r * .1)),
          p..color = const Color(0x77FFFFFF),
        );
    case Piece.sweet:
      const mix = [
        Color(0xFFE5391C),
        Color(0xFFF7A93B),
        Color(0xFFF08A6B),
        Color(0xFF8E6BC9),
        Color(0xFF55B36B),
      ];
      final c = light.on(
        m.color == mix.first
            ? mix[seed % mix.length]
            : (seed.isEven ? m.color : const Color(0xFFF2C75C)),
      );
      canvas
        ..drawCircle(Offset.zero, r * .95, p..color = c)
        ..drawCircle(Offset.zero, r * .5, p..color = Color.lerp(c, const Color(0xFFFFFFFF), .22)!)
        ..drawCircle(Offset(-r * .34, -r * .4), r * .2, p..color = const Color(0xAAFFFFFF));
    case Piece.sachet:
      final box = Rect.fromCenter(center: Offset.zero, width: r * 1.6, height: r * 1.9);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(box, Radius.circular(r * .16)), p..color = other)
        ..drawRect(Rect.fromLTRB(box.left, -r * .5, box.right, r * .42), p..color = body)
        ..drawRect(
          Rect.fromLTRB(box.left, box.top + r * .18, box.right, box.top + r * .26),
          p..color = shade.withValues(alpha: .4),
        )
        ..drawCircle(Offset(0, -r * .04), r * .26, p..color = other);
    case Piece.roll:
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .13
        ..color = other;
      canvas
        ..drawCircle(Offset.zero, r * .97, p..color = body)
        ..drawCircle(Offset.zero, r * .9, ring)
        ..drawCircle(Offset.zero, r * .58, ring)
        ..drawCircle(Offset.zero, r * .26, p..color = other);
    case Piece.vial:
      canvas
        ..drawRRect(
          RRect.fromLTRBR(-r * .34, -r, r * .34, -r * .56, Radius.circular(r * .1)),
          p..color = other,
        )
        ..drawRRect(
          RRect.fromLTRBR(-r * .62, -r * .6, r * .62, r * .95, Radius.circular(r * .24)),
          p..color = body,
        )
        ..drawRect(Rect.fromLTRB(-r * .62, -r * .12, r * .62, r * .48), p..color = other)
        ..drawRect(
          Rect.fromCenter(center: Offset(0, r * .18), width: r * .5, height: r * .16),
          p..color = body,
        )
        ..drawRect(Rect.fromCenter(center: Offset(0, r * .18), width: r * .16, height: r * .5), p);
  }
}

/// The outline of a glass that fills [r], without its lid.
Path glassPath(Glass glass, Rect r) {
  final w = r.width, h = r.height;
  switch (glass) {
    case Glass.jar:
      return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(w * .17)));
    case Glass.canister:
      return Path()..addRRect(
        RRect.fromRectAndCorners(
          r,
          topLeft: Radius.circular(w * .05),
          topRight: Radius.circular(w * .05),
          bottomLeft: Radius.circular(w * .07),
          bottomRight: Radius.circular(w * .07),
        ),
      );
    case Glass.bottle:
      final c = r.center.dx, neck = w * .29;
      return Path()
        ..moveTo(c - neck, r.top)
        ..lineTo(c + neck, r.top)
        ..lineTo(c + neck, r.top + h * .06)
        ..cubicTo(c + neck, r.top + h * .16, r.right, r.top + h * .14, r.right, r.top + h * .32)
        ..lineTo(r.right, r.bottom - w * .1)
        ..quadraticBezierTo(r.right, r.bottom, r.right - w * .1, r.bottom)
        ..lineTo(r.left + w * .1, r.bottom)
        ..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - w * .1)
        ..lineTo(r.left, r.top + h * .32)
        ..cubicTo(r.left, r.top + h * .14, c - neck, r.top + h * .16, c - neck, r.top + h * .06)
        ..close();
  }
}

/// Paints the front of the glass, over what is inside: a rim of light and one
/// long highlight.
void paintGlassFront(Canvas canvas, Glass glass, Rect r, IndoorLight light) {
  final path = glassPath(glass, r), w = r.width;
  canvas
    ..drawPath(
      path,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: light.night ? .05 : .12),
    )
    ..drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, w * .024)
        ..color = const Color(0xFFFFFFFF).withValues(alpha: light.night ? .4 : .8),
    )
    ..drawRRect(
      RRect.fromLTRBR(
        r.left + w * .1,
        r.top + r.height * .34,
        r.left + w * .17,
        r.bottom - r.height * .14,
        Radius.circular(w * .04),
      ),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: light.night ? .26 : .62),
    );
}

/// Paints the lid that belongs to the shape of the glass: a cork, a brass lid or
/// one with a knob. [lift] is how far it is raised, in pixels.
void paintLid(Canvas canvas, Glass glass, Rect r, IndoorLight light, {double lift = 0}) {
  final p = Paint(), c = r.center.dx, w = r.width, y = r.top - lift;
  switch (glass) {
    case Glass.jar:
      canvas
        ..drawCircle(Offset(c, y - w * .15), w * .075, p..color = light.on(const Color(0xFF1F5C42)))
        ..drawRRect(
          RRect.fromLTRBR(
            r.left + w * .08,
            y - w * .1,
            r.right - w * .08,
            y + w * .05,
            Radius.circular(w * .06),
          ),
          p..color = light.on(const Color(0xFF2F7D5B)),
        );
    case Glass.canister:
      canvas
        ..drawRRect(
          RRect.fromLTRBR(
            r.left - w * .02,
            y - w * .1,
            r.right + w * .02,
            y + w * .04,
            Radius.circular(w * .04),
          ),
          p..color = light.on(const Color(0xFFE3B24A)),
        )
        ..drawRect(
          Rect.fromLTRB(r.left - w * .02, y - w * .02, r.right + w * .02, y + w * .005),
          p..color = light.on(const Color(0xFFB98423)),
        );
    case Glass.bottle:
      canvas.drawPath(
        Path()..addPolygon([
          Offset(c - w * .25, y - w * .13),
          Offset(c + w * .25, y - w * .13),
          Offset(c + w * .21, y + w * .07),
          Offset(c - w * .21, y + w * .07),
        ], true),
        p..color = light.on(const Color(0xFFC68B55)),
      );
  }
}

/// The colour printed on the box of [m]. White tablets come in a blue one.
Color boxColor(Medicine m) =>
    m.color == const Color(0xFFFDFCF6) ? const Color(0xFF4E9BD6) : m.color;

/// A closed box as it comes from the chemist, standing in [r].
void paintBox(Canvas canvas, Rect r, Medicine m, IndoorLight light) {
  final p = Paint(),
      side = r.width * .2,
      front = Rect.fromLTRB(r.left, r.top + side * .5, r.right - side, r.bottom);
  final flank = Path()
    ..addPolygon([
      front.topRight,
      Offset(r.right, r.top),
      Offset(r.right, r.bottom - side * .5),
      front.bottomRight,
    ], true);
  final band = front.top + front.height * .56, u = front.width;
  canvas
    ..drawOval(
      Rect.fromCenter(
        center: r.bottomCenter + const Offset(3, 0),
        width: r.width * 1.16,
        height: 7,
      ),
      p..color = const Color(0x33102A20),
    )
    ..drawPath(
      Path()..addPolygon([
        front.topLeft,
        Offset(front.left + side, r.top),
        Offset(r.right, r.top),
        front.topRight,
      ], true),
      p..color = light.on(const Color(0xFFFFFFFF)),
    )
    ..drawPath(flank, p..color = light.on(const Color(0xFFDDD5C2)))
    ..drawRect(front, p..color = light.on(const Color(0xFFFFFBF2)))
    ..drawRect(
      Rect.fromLTRB(front.left, band, front.right, front.bottom),
      p..color = light.on(boxColor(m)),
    )
    ..drawPath(
      Path()..addPolygon([
        Offset(front.right, band),
        Offset(r.right, band - side * .5),
        Offset(r.right, r.bottom - side * .5),
        front.bottomRight,
      ], true),
      p..color = Color.lerp(light.on(boxColor(m)), const Color(0xFF2A1A3E), .24)!,
    )
    ..drawRect(
      Rect.fromLTWH(front.left + u * .16, front.top + u * .22, u * .26, u * .09),
      p..color = light.on(const Color(0xFF35A06F)),
    )
    ..drawRect(Rect.fromLTWH(front.left + u * .245, front.top + u * .135, u * .09, u * .26), p)
    ..save()
    ..translate(front.left + u * .68, band + (front.bottom - band) * .5);
  paintPiece(canvas, m, u * .15, light);
  canvas.restore();
}

/// Paints the box of the medicine called [name], and nothing else.
class CartonPainter extends CustomPainter {
  CartonPainter(this.name, this.light);
  final String name;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) => paintBox(
    canvas,
    Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .56),
      width: size.height * .68,
      height: size.height * .84,
    ),
    Medicine.of(name),
    light,
  );

  @override
  bool shouldRepaint(CartonPainter old) => old.name != name || old.light != light;
}

/// A glass on the shelf with [count] pieces in it. It glows amber when [time] is
/// given. While [filling] runs, everything above [had] falls in.
class GlassPainter extends CustomPainter {
  GlassPainter(this.name, this.count, this.light, {this.time, int? had, this.filling})
    : had = had ?? count,
      super(repaint: Listenable.merge([time, filling]));
  final String name;
  final int count, had;
  final IndoorLight light;

  /// The clock that the glow breathes by. Only given to glasses that are running
  /// low, below [HealthStore.lowStock]. Null means no glow.
  final ValueNotifier<double>? time;
  final Animation<double>? filling;

  /// How many pieces fill the glass to the shoulder. More are not drawn.
  static const full = 56;

  static int _pieces(Medicine m, int count) =>
      m.piece == Piece.roll ? (count * .45).ceil() : math.min(count, full);

  @override
  void paint(Canvas canvas, Size size) {
    final m = Medicine.of(name);
    final w = math.min(size.width * .74, size.height * .74);
    final r = Rect.fromLTRB(
      size.width / 2 - w / 2,
      size.height * .17,
      size.width / 2 + w / 2,
      size.height,
    );
    if (time case final time?) {
      final breath = .5 + .5 * math.sin(time.value * 1.8);
      final glow = Rect.fromCircle(center: r.center, radius: size.height * .72);
      canvas.drawRect(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFA928).withValues(alpha: .62 + .2 * breath),
              const Color(0x00FFA928),
            ],
          ).createShader(glow),
      );
    }
    canvas
      ..drawOval(
        Rect.fromCenter(center: r.bottomCenter + const Offset(4, 0), width: w * 1.1, height: 7),
        Paint()..color = const Color(0x33102A20),
      )
      ..drawPath(
        glassPath(m.glass, r),
        Paint()..color = light.on(const Color(0xFFE6F6F1)).withValues(alpha: light.night ? .2 : .6),
      )
      ..save()
      ..clipPath(glassPath(m.glass, r.deflate(2)));
    // The lid goes up, the new ones fall one after another, and it shuts.
    final t = filling?.value ?? 1;
    // Pieces lie in staggered rows, each a little out of line.
    final piece = w / 10.4, across = m.piece == Piece.roll ? 3 : 5;
    final radius = across == 3 ? piece * 1.62 : piece;
    final n = _pieces(m, count), lying = math.min(n, _pieces(m, had));
    final d = Dice(name.length * 7);
    for (var i = 0; i < n; i++) {
      final row = i ~/ across, col = i % across;
      final step = (w - 6 - radius * 2) / (across - 1 + .5);
      final at =
          Offset(
            r.left + 3 + radius + (col + (row.isOdd ? .5 : 0)) * step,
            r.bottom - 3 - radius - row * radius * (m.piece == Piece.capsule ? 1.22 : 1.62),
          ) +
          Offset((d.unit() - .5) * 2, (d.unit() - .5) * 2);
      final turn = (d.unit() - .5) * 1.5;
      final fell = i < lying
          ? 1.0
          : ((t - .16 - .5 * (i - lying) / (n - lying)) / .2).clamp(0.0, 1.0);
      if (fell == 0) break;
      final high = (1 - fell * fell) * (at.dy - r.top + radius);
      canvas
        ..save()
        ..translate(at.dx, at.dy - high)
        ..rotate(turn + (1 - fell) * 2);
      paintPiece(canvas, m, radius, light, seed: i * 3 + row);
      canvas.restore();
    }
    canvas.restore();
    paintGlassFront(canvas, m.glass, r, light);
    paintLid(
      canvas,
      m.glass,
      r,
      light,
      lift:
          w *
          .2 *
          (Curves.easeOut.transform((t / .12).clamp(0, 1)) -
              Curves.bounceOut.transform(((t - .84) / .16).clamp(0, 1))),
    );
  }

  @override
  bool shouldRepaint(GlassPainter old) =>
      old.name != name ||
      old.count != count ||
      old.had != had ||
      old.light != light ||
      old.time != time ||
      old.filling != filling;
}
