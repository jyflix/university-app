import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'desk_plan.dart';
import 'hall_case.dart';
import 'peepal.dart';

/// What moves in the hall by itself: the leaves outside, the dust in the
/// light, and the tag on the book that has been missing longest.
class HallLifePainter extends CustomPainter {
  HallLifePainter(this.plan, this.light, this.time, {required this.worst, required this.words})
    : super(repaint: time);
  final DeskPlan plan;
  final LibraryLight light;
  final ValueNotifier<double> time;

  /// The gap that has been open longest, and what its tag says.
  final Slot? worst;
  final TextPainter? words;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(0, plan.top)
      ..scale(plan.u);
    _outside(canvas, t);
    _dust(canvas, t);
    canvas.restore();
    if ((worst, words) case (final slot?, final words?)) _tag(canvas, slot, words, t);
  }

  void _outside(Canvas canvas, double t) {
    final box = plan.window;
    final r = Radius.circular(box.width / 2);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndCorners(box, topLeft: r, topRight: r));
    paintPeepalLeaves(canvas, box, light.sky, t);
    canvas.restore();
    final bar = Paint()
      ..color = light.cream
      ..strokeWidth = 3;
    final spring = box.top + box.width / 2;
    canvas
      ..drawLine(Offset(box.center.dx, box.top), box.bottomCenter, bar)
      ..drawLine(Offset(box.left, spring), Offset(box.right, spring), bar)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(box.left - 14, box.bottom, box.right + 14, box.bottom + 9),
          const Radius.circular(3),
        ),
        Paint()..color = light.woodLight,
      )
      ..drawRect(
        Rect.fromLTRB(box.left - 10, box.bottom + 9, box.right + 10, box.bottom + 12),
        Paint()..color = light.woodDark,
      );
  }

  void _dust(Canvas canvas, double t) {
    final day = 1 - light.lamps;
    if (day < .1) return;
    final box = plan.window;
    final beam = Path()
      ..addPolygon([
        box.topRight + const Offset(-14, 34),
        box.bottomRight,
        Offset(box.right + 60, DeskPlan.counter),
        Offset(box.right + 160, DeskPlan.counter),
      ], true);
    canvas.drawPath(
      beam,
      Paint()
        ..shader = ui.Gradient.linear(box.centerRight, box.centerRight + const Offset(130, 70), [
          const Color(0xFFFFE9B0).withValues(alpha: .26 * day),
          const Color(0x00FFE9B0),
        ]),
    );
    final d = Dice(12);
    final mote = Paint();
    for (var i = 0; i < 14; i++) {
      final along = (d.unit() + t * (.01 + d.unit() * .012)) % 1;
      final at = Offset(
        box.right - 6 + along * 118,
        box.top + 46 + along * 56 + (d.unit() - .5) * 38 + math.sin(t * .7 + i) * 4,
      );
      canvas.drawCircle(
        at,
        .8 + d.unit() * .7,
        mote
          ..color = const Color(0xFFFFF4D8).withValues(alpha: .8 * day * math.sin(along * math.pi)),
      );
    }
  }

  /// A paper tag on a thread. It keeps its size, so it can be read on any
  /// phone.
  void _tag(Canvas canvas, Slot slot, TextPainter words, double t) {
    final hook = plan.px(slot.box.bottomCenter + const Offset(0, 4));
    final w = words.width + 16, h = words.height + 8;
    final left = (hook.dx - w * .3).clamp(
      plan.px(Offset(plan.caseFrom, 0)).dx + 6,
      plan.size.width - w - 8,
    );
    // On a small phone the counter is close below the shelf, so the tag hangs
    // higher there.
    final low = plan.px(const Offset(0, DeskPlan.counter)).dy - 4 - hook.dy - h;
    final box = Rect.fromLTWH(left - hook.dx, math.min(7, low), w, h);
    canvas
      ..save()
      ..translate(hook.dx, hook.dy)
      ..rotate(math.sin(t * 1.1) * .03)
      ..drawRRect(
        RRect.fromRectAndRadius(box.translate(1, 2.4), const Radius.circular(4)),
        Paint()..color = const Color(0xFF12070C).withValues(alpha: .4),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = const Color(0xFFFFF4E2),
      )
      ..drawLine(
        Offset.zero,
        Offset(0, box.top + 3),
        Paint()
          ..strokeWidth = 1.4
          ..color = const Color(0xFFD8301F),
      )
      ..drawCircle(Offset(0, box.top + 4), 1.8, Paint()..color = const Color(0xFFD8301F));
    words.paint(canvas, Offset(box.left + 8, box.top + 4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(HallLifePainter old) =>
      old.plan != plan || old.light != light || old.worst != worst || old.words != words;
}
