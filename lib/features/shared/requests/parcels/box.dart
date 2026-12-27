import 'dart:math' as math;

import '../../../../core/core.dart';

/// What a parcel is packed in, going by the note the gate made.
enum Packing {
  carton,
  small,
  letter;

  factory Packing.of(Parcel p) {
    final n = p.note.toLowerCase();
    if (n.contains('envelope') || n.contains('letter') || n.contains('document')) return letter;
    return n.contains('small') || n.contains('medicine') ? small : carton;
  }

  /// Width and height, for a carton 100 wide.
  Size get size => switch (this) {
    carton => const Size(100, 74),
    small => const Size(78, 56),
    letter => const Size(92, 60),
  };
}

/// Paints a parcel for [name], with the middle of its lower edge on [base]. [u]
/// is how many pixels one unit of [Packing.size] takes. [open] runs from 0, a
/// closed parcel, to 1, where the flaps are up and you see what came.
void paintParcel(
  Canvas canvas,
  Offset base,
  double u,
  Parcel parcel,
  String name,
  IndoorLight light, {
  double open = 0,
}) {
  final wrap = Packing.of(parcel);
  final Size(:width, :height) = wrap.size;
  canvas
    ..save()
    ..translate(base.dx, base.dy)
    ..scale(u)
    ..translate(-width / 2, -height);
  wrap == Packing.letter
      ? _letter(canvas, width, height, light, open)
      : _carton(canvas, width, height, parcel, light, open);
  _label(
    canvas,
    Rect.fromLTWH(
      width * .08,
      height * (wrap == Packing.letter ? .42 : .34),
      width * .46,
      height * .46,
    ),
    parcel,
    name,
    light,
  );
  canvas.restore();
}

const _depth = 13.0;

void _carton(Canvas c, double w, double h, Parcel parcel, IndoorLight light, double open) {
  final front = light.on(const Color(0xFFD9A066)),
      side = light.on(const Color(0xFFB87F49)),
      top = light.on(const Color(0xFFEBBB84)),
      inner = light.on(const Color(0xFF8D5C33));
  final p = Paint();
  // The back wall and what lies in it are seen once the lid is up.
  if (open > 0) {
    c.drawPath(
      Path()..addPolygon([
        const Offset(0, 0),
        const Offset(_depth, -_depth),
        Offset(w + _depth, -_depth),
        Offset(w, 0),
      ], true),
      p..color = inner,
    );
    c.drawPath(
      Path()..addPolygon([
        const Offset(_depth, -_depth),
        Offset(w + _depth, -_depth),
        Offset(w + _depth + 4 * open, -_depth - 17 * open),
        Offset(_depth - 6 * open, -_depth - 17 * open),
      ], true),
      p..color = side.withValues(alpha: open),
    );
    _inside(c, w, h, parcel, light, open);
  } else {
    c.drawPath(
      Path()..addPolygon([
        const Offset(0, 0),
        const Offset(_depth, -_depth),
        Offset(w + _depth, -_depth),
        Offset(w, 0),
      ], true),
      p..color = top,
    );
  }
  c
    ..drawPath(
      Path()..addPolygon([
        Offset(w, 0),
        Offset(w + _depth, -_depth),
        Offset(w + _depth, h - _depth),
        Offset(w, h),
      ], true),
      p..color = side,
    )
    ..drawRect(Rect.fromLTWH(0, 0, w, h), p..color = front);
  // The front flap folds down over the edge.
  if (open > 0) {
    c
      ..drawPath(
        Path()..addPolygon([
          Offset.zero,
          Offset(w, 0),
          Offset(w + 5 * open, 15 * open),
          Offset(-5 * open, 15 * open),
        ], true),
        p..color = top,
      )
      ..drawLine(
        Offset(-5 * open, 15 * open),
        Offset(w + 5 * open, 15 * open),
        p
          ..color = side
          ..strokeWidth = 1,
      );
  }
  final tape = Paint()..color = light.on(const Color(0xFFF6DDA8));
  if (open == 0) {
    c.drawPath(
      Path()..addPolygon([
        Offset(w * .44, 0),
        Offset(w * .44 + _depth, -_depth),
        Offset(w * .58 + _depth, -_depth),
        Offset(w * .58, 0),
      ], true),
      tape,
    );
  }
  c.drawRect(Rect.fromLTRB(w * .44, open > 0 ? 15 * open : 0, w * .58, h * .24), tape);
}

/// Books if the note says so, otherwise something soft in tissue paper.
void _inside(Canvas c, double w, double h, Parcel parcel, IndoorLight light, double open) {
  c
    ..save()
    ..clipRect(Rect.fromLTRB(-20, -80, w + 30, 0));
  final rise = -34.0 * open + 14;
  final p = Paint();
  if (parcel.note.toLowerCase().contains('book')) {
    for (final (i, (color, tall)) in const [
      (Color(0xFF2B4C9B), 30.0),
      (Color(0xFFDB3515), 36.0),
      (Color(0xFF1F7A8C), 27.0),
      (Color(0xFFE8A12C), 33.0),
    ].indexed) {
      final r = Rect.fromLTWH(w * .2 + i * 13, rise - tall + 26, 11.5, tall + 30);
      c
        ..drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(1.5)),
          p..color = light.on(color),
        )
        ..drawRect(
          Rect.fromLTWH(r.left, r.top + 5, r.width, 2),
          p..color = light.on(const Color(0xFFFFE9C4)),
        );
    }
  } else {
    for (final (x, y, r) in const [(.3, 4.0, 14.0), (.5, -4.0, 17.0), (.72, 3.0, 14.0)]) {
      c.drawCircle(Offset(w * x, rise + y + 12), r, p..color = light.on(const Color(0xFFFBE3EC)));
    }
    c
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(w * .52, rise), width: 32, height: 26),
          const Radius.circular(4),
        ),
        p..color = light.on(const Color(0xFFC2447A)),
      )
      ..drawRect(
        Rect.fromCenter(center: Offset(w * .52, rise), width: 5, height: 26),
        p..color = light.on(const Color(0xFFFFD86B)),
      );
    for (final s in const [-1.0, 1.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(w * .52 + s * 5, rise - 15), width: 10, height: 6),
        p..color = light.on(const Color(0xFFFFD86B)),
      );
    }
  }
  c.restore();
}

void _letter(Canvas c, double w, double h, IndoorLight light, double open) {
  final p = Paint();
  final paper = light.on(const Color(0xFFF3E3BF)), dark = light.on(const Color(0xFFDCC694));
  if (open > 0) {
    // The sheet comes out of the top.
    final up = -34.0 * open;
    c
      ..drawPath(
        Path()..addPolygon([const Offset(0, 0), Offset(w / 2, -h * .5 * open), Offset(w, 0)], true),
        p..color = dark,
      )
      ..drawRect(
        Rect.fromLTWH(w * .09, up, w * .82, h * .7),
        p..color = light.on(const Color(0xFFFFFFFF)),
      );
    for (var i = 0; i < 3; i++) {
      c.drawRect(
        Rect.fromLTWH(w * .17, up + 7 + i * 7, w * (i == 2 ? .36 : .6), 2),
        p..color = light.on(const Color(0xFFB9B3C4)),
      );
    }
  }
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(2)),
    p..color = paper,
  );
  final fold = Paint()
    ..color = dark
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeJoin = StrokeJoin.round;
  if (open == 0) {
    c.drawPath(
      Path()
        ..moveTo(1, 1)
        ..lineTo(w / 2, h * .36)
        ..lineTo(w - 1, 1),
      fold,
    );
  }
  // A stamp with a gulmohar flower.
  final stamp = Rect.fromLTWH(w * .76, h * .46, w * .16, h * .34);
  c
    ..drawRect(stamp.inflate(1.4), p..color = light.on(const Color(0xFFFFFFFF)))
    ..drawRect(stamp, p..color = light.on(const Color(0xFF6CB2D8)));
  for (var i = 0; i < 5; i++) {
    c.drawCircle(
      stamp.center + Offset.fromDirection(i * math.pi * .4, 3.4),
      2.6,
      p..color = light.on(const Color(0xFFDB3515)),
    );
  }
}

/// The address, and who carried it.
void _label(Canvas c, Rect r, Parcel parcel, String name, IndoorLight light) {
  final p = Paint();
  c.drawRRect(
    RRect.fromRectAndRadius(r, const Radius.circular(2)),
    p..color = light.on(const Color(0xFFFFFFFF)),
  );
  void write(String text, Offset at, double size, Color color, double weight) {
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
      ..paint(c, at)
      ..dispose();
  }

  write(parcel.carrier, r.topLeft + const Offset(3.4, 2.6), 6, const Color(0xFF6A3FA0), 750);
  write(name, r.topLeft + const Offset(3.4, 10.5), 6.4, const Color(0xFF241C30), 640);
  var x = r.left + 3.4;
  for (var i = 0; x < r.right - 5; i++) {
    final wide = 1.0 + (int.parse(parcel.otp) >> (i % 11) & 1) * 1.1;
    c.drawRect(
      Rect.fromLTRB(x, r.bottom - 8.5, x + wide, r.bottom - 2.6),
      p..color = light.on(const Color(0xFF241C30)),
    );
    x += wide + 1.2;
  }
}
