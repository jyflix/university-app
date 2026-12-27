import 'dart:math' as math;

import '../../../core/core.dart';

/// One leaf of a peepal: a heart with a long tip that lets the rain run off.
/// It hangs down from the origin and is [s] long without the tip.
Path peepalLeaf(double s) => Path()
  ..moveTo(0, 0)
  ..cubicTo(-.12 * s, -.16 * s, -.52 * s, -.14 * s, -.5 * s, .24 * s)
  ..cubicTo(-.48 * s, .56 * s, -.12 * s, .66 * s, -.05 * s, .88 * s)
  ..quadraticBezierTo(-.02 * s, 1.05 * s, 0, 1.2 * s)
  ..quadraticBezierTo(.02 * s, 1.05 * s, .05 * s, .88 * s)
  ..cubicTo(.12 * s, .66 * s, .48 * s, .56 * s, .5 * s, .24 * s)
  ..cubicTo(.52 * s, -.14 * s, .12 * s, -.16 * s, 0, 0)
  ..close();

/// The boughs that reach across the window, without their leaves.
Path _boughs(Rect box) => Path()
  ..moveTo(box.right + 6, box.bottom - 30)
  ..cubicTo(
    box.right - 6,
    box.top + box.height * .5,
    box.right - 14,
    box.top + 40,
    box.right - 42,
    box.top + 26,
  )
  ..quadraticBezierTo(box.right - 72, box.top + 13, box.center.dx - 8, box.top + 22)
  ..moveTo(box.right - 14, box.top + 52)
  ..quadraticBezierTo(box.right - 34, box.top + 46, box.right - 50, box.top + 56);

/// The boughs of the tree outside the window [box]. The library is named after
/// it.
void paintPeepalTrunk(Canvas canvas, Rect box, SkyTone tone) {
  canvas.drawPath(
    _boughs(box),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF7A5542)),
  );
}

/// The leaves on the boughs, in a few greens with a young red one. They sway
/// with [time], in seconds.
void paintPeepalLeaves(Canvas canvas, Rect box, SkyTone tone, double time) {
  const spots = [
    (-98.0, 18.0, 17.0),
    (-84.0, 14.0, 20.0),
    (-70.0, 17.0, 23.0),
    (-54.0, 14.0, 21.0),
    (-40.0, 24.0, 25.0),
    (-26.0, 30.0, 23.0), //
    (-14.0, 44.0, 25.0),
    (-50.0, 54.0, 20.0),
    (-34.0, 48.0, 22.0),
    (-3.0, 60.0, 24.0),
    (-18.0, 12.0, 24.0),
    (-62.0, 4.0, 22.0),
    (-4.0, 26.0, 22.0), //
  ];
  final greens = [
    for (final c in const [
      Color(0xFF3E9A58),
      Color(0xFF2C7D49),
      Color(0xFF62B463),
      Color(0xFFD9774A),
    ])
      Paint()..color = tone.on(c),
  ];
  final vein = Paint()
    ..strokeWidth = .9
    ..strokeCap = StrokeCap.round
    ..color = tone.on(const Color(0xFFC9E6A6)).withValues(alpha: .7);
  for (final (i, (x, y, s)) in spots.indexed) {
    final gust = math.sin(time * .5 + x * .02) * .5 + .5;
    canvas
      ..save()
      ..translate(box.right + x, box.top + y)
      ..rotate(
        (i % 3 - 1) * .32 + math.sin(time * (1.3 + i % 4 * .22) + i * 1.7) * (.05 + .1 * gust),
      )
      ..drawPath(peepalLeaf(s), greens[i % 7 == 6 ? 3 : i % 3])
      ..drawLine(Offset(0, s * .06), Offset(0, s * .86), vein)
      ..restore();
  }
}
