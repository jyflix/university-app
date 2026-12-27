import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../rounds/plan_layout.dart';
import '../rounds/plan_painter.dart';

/// The plan of the campus in red light, with whoever needs help standing where
/// they are. A place that is not on the plan gets a road sign with its name.
class AlertPlan extends StatelessWidget {
  const AlertPlan({super.key, required this.alert, required this.clear});
  final SosAlert alert;
  final double clear;

  /// The place on the plan that an alert names, if it is on it. "Kaveri 304"
  /// is Kaveri House, but a bus on Lake Road is not at the Bus Bay.
  static Place? placeOf(String name) {
    final said = name.toLowerCase();
    bool has(String word) => RegExp('\\b$word').hasMatch(said);
    return University.places.where((p) => said.contains(p.name.toLowerCase())).firstOrNull ??
        University.places
            .where(
              (p) =>
                  p.id != 'bus' &&
                  p.id != 'gate' &&
                  (has(p.id) || has(p.name.toLowerCase().split(' ').first)),
            )
            .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people;
    final place = placeOf(alert.place);
    return LayoutBuilder(
      builder: (context, box) {
        final plan = PlanLayout(box.biggest, clear, [
          for (final c in context.campus.safety.patrol) c.id,
        ]);
        Widget layer(CustomPainter painter) => Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: painter)),
        );
        return ExcludeSemantics(
          child: Stack(
            children: [
              layer(PlanPainter(plan, now.hour + now.minute / 60)),
              layer(_RedLight(plan, place, alert.status == AlertStatus.resolved)),
              layer(
                _HelpPainter(
                  plan,
                  place,
                  alert.place,
                  alert.status,
                  people.byId(alert.personId).face,
                  people.find(alert.responderId)?.face,
                  Ambient.of(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Red over everything but the place itself, and dark for the headline.
class _RedLight extends CustomPainter {
  const _RedLight(this.plan, this.place, this.over);
  final PlanLayout plan;
  final Place? place;
  final bool over;

  @override
  void paint(Canvas canvas, Size size) {
    final tint = over ? const Color(0xFF12303A) : const Color(0xFF4A0D16);
    final all = Offset.zero & size;
    if (place == null) {
      canvas.drawRect(all, Paint()..color = tint.withValues(alpha: .74));
    } else {
      final middle = plan.at(place!.id) - Offset(0, plan.unit * .3);
      for (final grow in const [0.0, 14.0]) {
        canvas.drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(all)
            ..addOval(Rect.fromCircle(center: middle, radius: plan.unit * 1.35 + grow)),
          Paint()..color = tint.withValues(alpha: .54),
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, plan.clear + 34),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, plan.clear - 26), Offset(0, plan.clear + 34), [
          tint.withValues(alpha: .86),
          tint.withValues(alpha: 0),
        ]),
    );
  }

  @override
  bool shouldRepaint(_RedLight old) => old.plan != plan || old.place != place || old.over != over;
}

/// Whoever called, the rings around them and whoever is on the way.
class _HelpPainter extends CustomPainter {
  _HelpPainter(this.plan, this.place, this.name, this.status, this.face, this.helper, this.time)
    : super(repaint: time);
  final PlanLayout plan;
  final Place? place;

  /// The place in the words of the alert.
  final String name;
  final AlertStatus status;
  final Face face;
  final Face? helper;
  final ValueNotifier<double> time;

  late final _sign = TextPainter(
    text: TextSpan(
      text: name,
      style: T.label.size(15).copyWith(color: const Color(0xFFFFFFFF), height: 1.15),
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: math.min(150, plan.size.width * .4));

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final over = status == AlertStatus.resolved;
    // Somebody at a place that is not on the plan stands in front of it,
    // larger, beside the road sign.
    final off = place == null;
    final u = off ? math.min(66.0, (size.height - plan.clear) / 3) : plan.unit;
    final at = off ? Offset(size.width * .3, size.height - 50) : plan.at(place!.id);
    if (!over) {
      for (var i = 0; i < 3; i++) {
        final beat = (t * .5 + i / 3) % 1;
        canvas.drawCircle(
          off ? at - Offset(0, u * .9) : at,
          u * (.5 + 1.9 * beat),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - beat) + .5
            ..color = const Color(0xFFFF6A52).withValues(alpha: .95 * (1 - beat)),
        );
      }
    }
    if (off) _roadSign(canvas, Offset(size.width * .3 + u * 1.9, size.height - 50), u);
    if (status == AlertStatus.responding) _way(canvas, at, t);
    paintFigure(
      canvas,
      at + const Offset(0, 6),
      u * (off ? 1.9 : 1.5),
      face,
      raise: over ? .1 : .86 + .1 * math.sin(t * 4),
      lids: 0,
    );
    if (helper != null && status != AlertStatus.open) {
      final from = plan.at('gate');
      paintFigure(
        canvas,
        over ? at + Offset(u * .8, 7) : Offset.lerp(from, at, off ? .1 : .3)! + const Offset(0, 5),
        (off ? plan.unit : u) * 1.3,
        helper!,
        step: over ? 0 : t * 2.4,
      );
    }
  }

  /// The sort of sign that stands at any road, with the name the phone gave.
  void _roadSign(Canvas canvas, Offset foot, double u) {
    final board = Rect.fromCenter(
      center: foot - Offset(-_sign.width * .1, u * 1.35),
      width: _sign.width + 30,
      height: _sign.height + 20,
    );
    final p = Paint();
    canvas
      ..drawOval(
        Rect.fromCenter(center: foot + const Offset(0, 5), width: 26, height: 7),
        p..color = const Color(0x55000000),
      )
      ..drawRect(
        Rect.fromLTRB(foot.dx - 3, board.bottom - 4, foot.dx + 3, foot.dy + 5),
        p..color = const Color(0xFFAEB4C2),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(board, const Radius.circular(7)),
        p..color = const Color(0xFFFFFFFF),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(board.deflate(2.5), const Radius.circular(5)),
        p..color = const Color(0xFF17694A),
      );
    _sign.paint(canvas, board.center - Offset(_sign.width / 2, _sign.height / 2));
  }

  /// Dots that run from the gate to whoever waits.
  void _way(Canvas canvas, Offset to, double t) {
    final from = plan.at('gate');
    final far = (to - from).distance;
    final p = Paint()..color = const Color(0xFFFFE9B8);
    for (var d = (t * 22) % 11; d < far; d += 11) {
      canvas.drawCircle(Offset.lerp(from, to, d / far)!, 2.6, p);
    }
  }

  @override
  bool shouldRepaint(_HelpPainter old) =>
      old.plan != plan ||
      old.status != status ||
      old.place != place ||
      old.name != name ||
      old.face != face ||
      old.helper != helper;
}
