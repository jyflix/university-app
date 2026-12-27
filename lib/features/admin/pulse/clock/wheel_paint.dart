import 'dart:math' as math;

import '../../../../core/core.dart';
import '../parts.dart';
import 'room_light.dart';
import 'train.dart';

/// The colours of a wheel's metal: the plate, the teeth where they are dull,
/// and the teeth where they are polished.
typedef Metal = ({Color plate, Color dull, Color bright});

const Metal _brass = (plate: Color(0xFFDCA33A), dull: Color(0xFFA36F26), bright: Color(0xFFFFDC84));
const Metal _ink = (plate: Color(0xFF3553B4), dull: Color(0xFF243A86), bright: Color(0xFF8FB0FF));
const Metal _lotus = (plate: Color(0xFFD23A78), dull: Color(0xFF97224F), bright: Color(0xFFFFB0CC));

/// The metal that the wheel of [part] is made of.
Metal metalOf(Part part) => switch (part) {
  Part.classes || Part.library || Part.repairs => _brass,
  Part.hostel || Part.kitchen => _ink,
  Part.fees => _lotus,
};

/// The metal of the red wheel that says somebody needs help. That wheel is not
/// part of the train.
const Metal alarmMetal = (
  plate: Color(0xFFD9281C),
  dull: Color(0xFF9E1710),
  bright: Color(0xFFFF7A68),
);

/// Paints a wheel of the train around [at]. [polished] is the share of its edge
/// that shines, 0 to 1, starting at the top. The shine stays in its place while
/// the wheel turns, so the share can be read off at any moment.
void paintWheel(
  Canvas canvas,
  Wheel wheel,
  Offset at,
  double angle,
  double polished,
  RoomLight light, {
  double scale = 1,
  double lift = 0,
  Metal? metal,
}) {
  final m = metal ?? metalOf(wheel.part);
  final r = wheel.radius;
  final p = Paint();
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(scale);
  // The shadow does not turn with the wheel.
  canvas
    ..save()
    ..translate(3 + lift * 5, 5 + lift * 9)
    ..rotate(angle)
    ..drawPath(wheel.body, p..color = const Color(0xFF150A1E).withValues(alpha: .34))
    ..restore();
  // A darker copy a little further down gives the plate its thickness.
  canvas
    ..save()
    ..translate(0, 2.4)
    ..rotate(angle)
    ..drawPath(wheel.body, p..color = light.on(Color.lerp(m.dull, const Color(0xFF1B0F28), .42)!))
    ..restore();
  canvas
    ..save()
    ..rotate(angle)
    ..drawPath(wheel.body, p..color = light.on(m.plate))
    ..drawPath(wheel.rim, p..color = light.on(m.dull))
    ..restore();
  if (polished > 0) {
    canvas.save();
    if (polished < 1) canvas.clipPath(_sector(wheel.reach * 1.1, polished));
    canvas
      ..rotate(angle)
      ..drawPath(wheel.rim, p..color = light.on(m.bright))
      ..restore();
  }
  // A groove, the hub, and the light on the shoulder of the plate.
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawCircle(
      Offset.zero,
      r * .79,
      line
        ..strokeWidth = r * .022
        ..color = light.on(Color.lerp(m.dull, const Color(0xFF1B0F28), .3)!),
    )
    ..drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * .755),
      -2.75,
      .95,
      false,
      line
        ..strokeWidth = r * .032
        ..color = light.cream.withValues(alpha: .55),
    )
    ..drawCircle(Offset.zero, r * .3, p..color = light.on(Color.lerp(m.plate, m.dull, .5)!))
    ..drawCircle(Offset.zero, r * .13, p..color = light.on(m.bright))
    ..restore();
}

Path _sector(double r, double share) => Path()
  ..moveTo(0, 0)
  ..arcTo(Rect.fromCircle(center: Offset.zero, radius: r), -math.pi / 2, share * 2 * math.pi, false)
  ..close();

/// Lays out what is written on the enamel plates, and keeps it, so that each
/// text is laid out only once per size.
class PlateInk {
  final _kept = <(String, double, bool), TextPainter>{};

  TextPainter of(String text, double size, {bool figure = false}) => _kept.putIfAbsent(
    (text, size, figure),
    () => TextPainter(
      text: TextSpan(
        text: text,
        style: figure
            ? T.figure.size(size).weight(760).tint(Hues.slipInk)
            : T.tiny.size(size).weight(640).tint(Hues.slipInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  void dispose() {
    for (final p in _kept.values) {
      p.dispose();
    }
  }
}

/// The size of the plate that [paintPlate] draws for [figure] and [name].
Size plateSize(PlateInk ink, String figure, String name, double k) {
  final a = ink.of(figure, 21, figure: true), b = ink.of(name, 12);
  return Size(math.max(a.width, b.width) + 18, a.height + b.height + 9) * k;
}

/// Paints a small enamel plate with a number and what it counts. [flip] from 1
/// to 0 turns it over to a new number.
void paintPlate(
  Canvas canvas,
  Offset at,
  PlateInk ink,
  String figure,
  String name,
  RoomLight light, {
  double k = 1,
  double flip = 0,
  Color? rim,
}) {
  final size = plateSize(ink, figure, name, 1);
  final box = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset.zero, width: size.width, height: size.height),
    const Radius.circular(7),
  );
  final a = ink.of(figure, 21, figure: true), b = ink.of(name, 12);
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(k, k * (math.cos(flip * math.pi)).abs().clamp(.04, 1))
    ..drawRRect(
      box.shift(const Offset(1.2, 3)),
      Paint()..color = const Color(0xFF150A1E).withValues(alpha: .4),
    )
    ..drawRRect(box, Paint()..color = light.cream)
    ..drawRRect(
      box.deflate(2.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = rim ?? light.iron.withValues(alpha: .55),
    );
  a.paint(canvas, Offset(-a.width / 2, -size.height / 2 + 5));
  b.paint(canvas, Offset(-b.width / 2, size.height / 2 - b.height - 4.5));
  canvas.restore();
}
