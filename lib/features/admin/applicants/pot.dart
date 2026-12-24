import '../../../core/core.dart';

const _clay = Color(0xFFC4673F), _clayDeep = Color(0xFF9E4C31), _clayLight = Color(0xFFDD8A5F), _soil = Color(0xFF4A2C25), _leaf = Color(0xFF3F9A4B), _leafDark = Color(0xFF2C7A3B);

/// A clay pot with whatever has grown in it by [stage], standing on [base].
/// [h] is the height of the pot; the plant may grow to twice that above it.
/// [ghost] draws only the empty pot, for stages that are still ahead.
void paintPot(Canvas canvas, Offset base, double h, Stage stage, {required Color Function(Color) on, bool ghost = false, bool dry = false, double sway = 0}) {
  final p = Paint();
  Color c(Color color) => ghost ? on(color).withValues(alpha: .3) : on(color);
  canvas
    ..save()
    ..translate(base.dx, base.dy);
  final w = h * .92;
  canvas
    ..drawOval(Rect.fromCenter(center: Offset(h * .06, 0), width: w * .95, height: h * .13), p..color = const Color(0x3D150A1E))
    ..drawOval(Rect.fromCenter(center: Offset(0, -h * .74), width: w * .9, height: h * .16), p..color = c(_soil));
  if (!ghost) _plant(canvas, h, stage, on, dry: dry, sway: sway);
  final body = Path()
    ..moveTo(-w * .43, -h * .72)
    ..lineTo(w * .43, -h * .72)
    ..lineTo(w * .3, -h * .04)
    ..quadraticBezierTo(w * .29, 0, w * .24, 0)
    ..lineTo(-w * .24, 0)
    ..quadraticBezierTo(-w * .29, 0, -w * .3, -h * .04)
    ..close();
  canvas
    ..drawPath(body, p..color = c(_clay))
    ..drawPath(Path()..addPolygon([Offset(w * .14, -h * .7), Offset(w * .43, -h * .7), Offset(w * .29, 0), Offset(w * .1, 0)], true), p..color = c(_clayDeep))
    ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-w * .5, -h * .76, w * .5, -h * .55), Radius.circular(h * .05)), p..color = c(_clayLight))
    ..drawRect(Rect.fromLTRB(-w * .44, -h * .55, w * .44, -h * .5), p..color = c(_clayDeep))
    ..restore();
}

void _plant(Canvas canvas, double h, Stage stage, Color Function(Color) on, {required bool dry, required double sway}) {
  final green = on(dry ? const Color(0xFFA98B52) : _leaf), dark = on(dry ? const Color(0xFF86693B) : _leafDark);
  final p = Paint()..color = green;
  final stem = Paint()
    ..color = dark
    ..strokeWidth = h * .07
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final top = -h * .74;
  void leaf(double x, double y, double long, double turn) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn + sway)
      ..drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(long * .35, -long * .34, long, 0)
            ..quadraticBezierTo(long * .35, long * .3, 0, 0),
          p)
      ..restore();
  }

  switch (stage) {
    case Stage.enquiry:
      canvas.drawOval(Rect.fromCenter(center: Offset(0, top - h * .03), width: h * .2, height: h * .13), p..color = on(const Color(0xFFE0B36A)));
    case Stage.applied:
      canvas.drawLine(Offset(0, top), Offset(0, top - h * .26), stem);
      leaf(0, top - h * .25, h * .3, -.6);
      leaf(0, top - h * .25, h * .3, -2.5);
    case Stage.verified || Stage.offered || Stage.enrolled:
      final tall = h * (stage == Stage.verified ? .85 : 1.05);
      canvas.drawPath(
          Path()
            ..moveTo(0, top)
            ..quadraticBezierTo(h * .06, top - tall * .5, sway * h, top - tall),
          stem);
      for (final (i, side) in const [(.25, 1), (.42, -1), (.6, 1), (.78, -1)]) {
        leaf(h * .03, top - tall * i, h * (.46 - i * .2), side > 0 ? -.45 : -2.69);
      }
      final head = Offset(sway * h, top - tall);
      if (stage == Stage.verified) leaf(head.dx, head.dy, h * .26, -1.57);
      if (stage != Stage.verified) {
        canvas
          ..save()
          ..translate(head.dx, head.dy - h * .06);
        paintBlossom(canvas, h * (stage == Stage.offered ? .3 : .46), RoleLook.of(Role.admissions).flower, open: stage == Stage.offered ? .28 : 1, shade: h > 26);
        canvas.restore();
      }
  }
}
