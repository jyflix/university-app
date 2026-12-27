import 'dart:math' as math;

import '../../../core/core.dart';

/// How a parcel looks, going by the note made when it came in.
enum BoxLook {
  large('Large box', Icons.inventory_2_rounded, Size(104, 78)),
  small('Small box', Icons.widgets_rounded, Size(74, 52)),
  letter('Envelope', Icons.mail_rounded, Size(88, 56));

  const BoxLook(this.label, this.icon, this.size);
  final String label;
  final IconData icon;

  /// The size of the front in pixels, where the shelf has room for it. Elsewhere
  /// [paintBox] scales it.
  final Size size;

  factory BoxLook.of(String note) {
    final n = note.toLowerCase();
    if (n.contains('envelope') || n.contains('letter') || n.contains('document')) return letter;
    return n.contains('small') || n.contains('medicine') ? small : large;
  }
}

/// Paints a parcel that stands on [base], the middle of its lower edge. [u] is
/// the scale, 1 for [BoxLook.size] as it is. [open] lifts the flap, from 0 to 1.
void paintBox(
  Canvas canvas,
  Offset base,
  double u,
  BoxLook look, {
  required String carrier,
  required String name,
  required int seed,
  required IndoorLight light,
  double open = 0,
}) {
  final Size(:width, :height) = look.size;
  canvas
    ..save()
    ..translate(base.dx, base.dy)
    ..scale(u)
    ..translate(-width / 2, -height);
  look == BoxLook.letter
      ? _letter(canvas, width, height, light, open)
      : _carton(canvas, width, height, light, open);
  _label(
    canvas,
    Rect.fromLTWH(
      width * .08,
      height * (look == BoxLook.small ? .28 : .36),
      width * .54,
      look == BoxLook.small ? 31 : height * .5,
    ),
    carrier,
    name,
    seed,
    light,
  );
  canvas.restore();
}

void _carton(Canvas c, double w, double h, IndoorLight light, double open) {
  const d = 13.0;
  final front = light.on(const Color(0xFFD9A066)),
      side = light.on(const Color(0xFFB87F49)),
      top = light.on(const Color(0xFFEBBB84));
  final p = Paint();
  void poly(List<Offset> points, Color color) =>
      c.drawPath(Path()..addPolygon(points, true), p..color = color);
  poly([
    Offset.zero,
    const Offset(d, -d),
    Offset(w + d, -d),
    Offset(w, 0),
  ], open > 0 ? light.on(const Color(0xFF7A4E2A)) : top);
  if (open > 0) {
    // Tissue paper, and light on it.
    c
      ..save()
      ..clipRect(Rect.fromLTRB(-20, -60, w + 40, 0));
    for (final (x, r) in const [(.28, 13.0), (.52, 17.0), (.76, 13.0)]) {
      c.drawCircle(
        Offset(w * x + 5, 8 - 17 * open),
        r,
        p..color = light.on(x == .52 ? const Color(0xFFFFFFFF) : const Color(0xFFFBE3EC)),
      );
    }
    c.restore();
    // The lid swings back past upright.
    final a = open * 1.9, reach = d * 1.5;
    poly([
      const Offset(d, -d),
      Offset(w + d, -d),
      Offset(w + d + math.sin(a) * 5, -d - math.sin(a) * reach * 1.5),
      Offset(d + math.sin(a) * 5, -d - math.sin(a) * reach * 1.5),
    ], side);
  }
  poly([Offset(w, 0), Offset(w + d, -d), Offset(w + d, h - d), Offset(w, h)], side);
  c.drawRect(Rect.fromLTWH(0, 0, w, h), p..color = front);
  if (open > 0) {
    poly([
      Offset.zero,
      Offset(w, 0),
      Offset(w + 4 * open, 14 * open),
      Offset(-4 * open, 14 * open),
    ], top);
  }
  final tape = light.on(const Color(0xFFF6DDA8));
  if (open == 0) {
    poly([
      Offset(w * .66, 0),
      Offset(w * .66 + d, -d),
      Offset(w * .8 + d, -d),
      Offset(w * .8, 0),
    ], tape);
  }
  c.drawRect(Rect.fromLTRB(w * .66, 14 * open, w * .8, h * .3), p..color = tape);
}

void _letter(Canvas c, double w, double h, IndoorLight light, double open) {
  final p = Paint();
  final dark = light.on(const Color(0xFFDCC694));
  if (open > 0) {
    c
      ..drawPath(
        Path()..addPolygon([Offset.zero, Offset(w / 2, -h * .5 * open), Offset(w, 0)], true),
        p..color = dark,
      )
      ..drawRect(
        Rect.fromLTWH(w * .1, -22 * open, w * .8, h * .6),
        p..color = light.on(const Color(0xFFFFFFFF)),
      );
  }
  c.drawRRect(
    RRect.fromLTRBR(0, 0, w, h, const Radius.circular(2)),
    p..color = light.on(const Color(0xFFF3E3BF)),
  );
  if (open == 0) {
    c.drawPath(
      Path()
        ..moveTo(1, 1)
        ..lineTo(w / 2, h * .34)
        ..lineTo(w - 1, 1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = dark,
    );
  }
  c.drawRect(
    Rect.fromLTWH(w * .76, h * .5, w * .16, h * .32),
    p..color = light.on(const Color(0xFFDB3515)),
  );
}

/// Who it is for, who brought it, and a bar code.
void _label(Canvas c, Rect r, String carrier, String name, int seed, IndoorLight light) {
  final p = Paint();
  c.drawRRect(
    RRect.fromRectAndRadius(r, const Radius.circular(2)),
    p..color = light.on(const Color(0xFFFFFFFF)),
  );
  void write(String text, double y, double size, Color color, double weight) {
    final t = TextPainter(
      text: TextSpan(
        text: text,
        style: T.label.weight(weight).size(size).copyWith(height: 1.05, color: light.on(color)),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: r.width - 6);
    t
      ..paint(c, r.topLeft + Offset(3.4, y))
      ..dispose();
  }

  write(name, 2.6, 8.4, Hues.slipInk, 720);
  write(carrier, 12, 6.4, const Color(0xFF6A3FA0), 650);
  var x = r.left + 3.4;
  for (var i = 0; x < r.right - 5; i++) {
    final wide = 1.0 + (seed >> (i % 11) & 1) * 1.1;
    c.drawRect(
      Rect.fromLTRB(x, r.bottom - 7, x + wide, r.bottom - 2.4),
      p..color = light.on(Hues.slipInk),
    );
    x += wide + 1.3;
  }
}
