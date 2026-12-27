import 'dart:math' as math;

import '../../../core/core.dart';

/// The shape of a kind of job, as a solid silhouette in a box of 24 by 24:
/// a tap, a plug, a chair, an antenna, a broom, a door, a bus, a fence.
Path jobShape(JobKind kind) => _shapes[kind]!;

final _shapes = {
  JobKind.water: _join([
    Path()..addRRect(RRect.fromLTRBR(3, 8, 6, 17, const Radius.circular(1.2))),
    Path()
      ..moveTo(5, 10)
      ..lineTo(14, 10)
      ..cubicTo(18.6, 10, 20.4, 12.4, 20.4, 16.6)
      ..lineTo(15.8, 16.6)
      ..cubicTo(15.8, 15, 15.2, 14.6, 14, 14.6)
      ..lineTo(5, 14.6)
      ..close(),
    Path()..addRect(const Rect.fromLTRB(9.4, 5, 11.8, 11)),
    Path()..addRRect(RRect.fromLTRBR(5.4, 2.6, 15.8, 5.8, const Radius.circular(1.6))),
    Path()
      ..moveTo(18.1, 18)
      ..cubicTo(20, 20.6, 20.2, 23, 18.1, 23)
      ..cubicTo(16, 23, 16.2, 20.6, 18.1, 18)
      ..close(),
  ]),
  JobKind.power: _join([
    Path()..addRRect(RRect.fromLTRBR(6.6, 1.6, 9.2, 8, const Radius.circular(1.2))),
    Path()..addRRect(RRect.fromLTRBR(14.8, 1.6, 17.4, 8, const Radius.circular(1.2))),
    Path()
      ..moveTo(4, 7.4)
      ..lineTo(20, 7.4)
      ..lineTo(20, 11)
      ..cubicTo(20, 15.4, 17, 17.6, 13.4, 18)
      ..lineTo(13.4, 23)
      ..lineTo(10.6, 23)
      ..lineTo(10.6, 18)
      ..cubicTo(7, 17.6, 4, 15.4, 4, 11)
      ..close(),
  ]),
  JobKind.furniture: _join([
    Path()..addRRect(RRect.fromLTRBR(5, 1.4, 8, 22.8, const Radius.circular(1.4))),
    Path()..addRRect(RRect.fromLTRBR(5, 3, 9.4, 10.6, const Radius.circular(1.6))),
    Path()..addRRect(RRect.fromLTRBR(5, 12.4, 19.4, 15.8, const Radius.circular(1.5))),
    Path()..addRRect(RRect.fromLTRBR(16.2, 14, 19, 22.8, const Radius.circular(1.4))),
  ]),
  JobKind.network: _join([
    Path()..addRRect(RRect.fromLTRBR(3, 15.6, 21, 22, const Radius.circular(2.2))),
    Path()..addRRect(RRect.fromLTRBR(10.8, 8, 13.2, 17, const Radius.circular(1))),
    Path()..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 2.5)),
    _arc(const Offset(12, 8), 6.6, 1.1),
    _arc(const Offset(12, 8), 10.4, 1),
  ]),
  JobKind.cleaning: _join([
    Path()..addPolygon(const [
      Offset(18.4, .8),
      Offset(20.8, 2.2),
      Offset(13.2, 13.4),
      Offset(10.8, 12),
    ], true),
    Path()
      ..moveTo(9.2, 10.8)
      ..lineTo(15, 14.4)
      ..cubicTo(15.4, 18, 14.4, 21, 12.2, 23)
      ..lineTo(2.6, 17.4)
      ..cubicTo(5, 16.4, 7.4, 14, 9.2, 10.8)
      ..close(),
  ]),
  JobKind.other: Path()
    ..fillType = PathFillType.evenOdd
    ..addRRect(RRect.fromLTRBR(5.4, 1.4, 18.6, 22.8, const Radius.circular(1.8)))
    ..addOval(Rect.fromCircle(center: const Offset(15.6, 12.6), radius: 1.4)),
  JobKind.bus: _join([
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(RRect.fromLTRBR(1.4, 4, 22.6, 18.6, const Radius.circular(3)))
      ..addRRect(RRect.fromLTRBR(4, 7, 9.6, 11.6, const Radius.circular(1)))
      ..addRRect(RRect.fromLTRBR(11.6, 7, 20, 11.6, const Radius.circular(1))),
    for (final x in const [7.0, 17.0])
      Path()..addOval(Rect.fromCircle(center: Offset(x, 18.8), radius: 2.8)),
  ]),
  JobKind.grounds: _join([
    for (final x in const [2.0, 9.5, 17.0])
      Path()..addPolygon([
        Offset(x, 22.8),
        Offset(x, 5),
        Offset(x + 2.5, 1.8),
        Offset(x + 5, 5),
        Offset(x + 5, 22.8),
      ], true),
    for (final y in const [8.6, 16.0]) Path()..addRect(Rect.fromLTRB(.8, y, 23.2, y + 2.6)),
  ]),
};

Path _join(List<Path> parts) => parts.reduce((a, b) => Path.combine(PathOperation.union, a, b));

/// One wave of an antenna, on both sides.
Path _arc(Offset c, double r, double half) {
  Path wave(double middle) => Path()
    ..arcTo(Rect.fromCircle(center: c, radius: r + 1.1), middle - half / 2, half, true)
    ..arcTo(Rect.fromCircle(center: c, radius: r - 1.1), middle + half / 2, -half, false)
    ..close();
  return Path.combine(PathOperation.union, wave(-math.pi * .13), wave(-math.pi * .87));
}

/// Paints the shape of [kind] in a square of [size] with an outline of [halo]
/// that keeps it apart from the lines behind it.
void paintJobShape(
  Canvas canvas,
  Offset middle,
  double size,
  JobKind kind, {
  required Color color,
  required Color halo,
}) {
  final shape = jobShape(kind);
  canvas
    ..save()
    ..translate(middle.dx - size / 2, middle.dy - size / 2)
    ..scale(size / 24)
    ..drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.2
        ..strokeJoin = StrokeJoin.round
        ..color = halo,
    )
    ..drawPath(shape, Paint()..color = color)
    ..restore();
}

/// A small square of blueprint with the shape of a job on it, for the start of
/// a row.
class JobTile extends StatelessWidget {
  const JobTile(this.kind, {super.key, required this.paper, required this.color, this.size = 48});
  final JobKind kind;
  final Color paper;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _TilePainter(kind, paper, color));
}

class _TilePainter extends CustomPainter {
  _TilePainter(this.kind, this.paper, this.color);
  final JobKind kind;
  final Color paper, color;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final grid = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .13);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(all, const Radius.circular(9)))
      ..drawRect(all, Paint()..color = paper);
    for (var i = size.width / 5; i < size.width - 1; i += size.width / 5) {
      canvas
        ..drawLine(Offset(i, 0), Offset(i, size.height), grid)
        ..drawLine(Offset(0, i), Offset(size.width, i), grid);
    }
    canvas.restore();
    paintJobShape(canvas, all.center, size.width * .58, kind, color: color, halo: paper);
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.kind != kind || old.paper != paper || old.color != color;
}
