import 'dart:math' as math;

import '../../../core/core.dart';
import 'kitchen_light.dart';

/// Words painted in the kitchen, laid out once and kept.
class TicketInk {
  final _words = <(String, TextStyle), TextPainter>{};

  TextPainter of(String text, TextStyle style) => _words.putIfAbsent(
    (text, style),
    () => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(),
  );

  void dispose() {
    for (final p in _words.values) {
      p.dispose();
    }
  }
}

/// The short name of a dish for a ticket, from its id: `dosa`, `vada pav`.
String shortDish(String id) => id == 'vadapav' ? 'vada pav' : id;

/// What the kitchen writes on one ticket.
class TicketWords {
  TicketWords(Order o, DateTime now, {required this.allergy})
    : number = '${o.token}',
      lines = [for (final e in o.lines.entries) '${e.value} ${shortDish(e.key)}'],
      minutes = math.max(0, now.difference(o.placedAt).inMinutes),
      noted = o.note.isNotEmpty;
  final String number;
  final List<String> lines;
  final int minutes;
  final bool noted;

  /// Whether the customer is allergic to something on it.
  final bool allergy;

  /// How old the paper looks, from 0 to 1 after ten minutes.
  double get age => (minutes / 10).clamp(0, 1);
  bool get late => minutes >= 8;
}

/// Pink paper that hangs from [anchor], turned by [angle]. [whole] is 1 for the
/// ticket on the rail and 0 for the small stub that goes with the food.
void paintTicket(
  Canvas canvas,
  TicketWords words,
  TicketInk ink,
  KitchenLight light, {
  required Offset anchor,
  required double angle,
  required Size full,
  required Size stub,
  double whole = 1,
  double lift = 0,
  bool clip = true,
  double bend = 0,
}) {
  final size = Size.lerp(stub, full, whole)!;
  final w = size.width, h = size.height;
  final age = words.age * whole;
  final paper = light.paper(Color.lerp(Paper.pink.day, const Color(0xFFF1B79A), age * .55)!);
  final body = _shape(w, h, age, bend);
  canvas
    ..save()
    ..translate(anchor.dx, anchor.dy)
    ..rotate(angle)
    ..drawPath(
      body.shift(Offset(2 + lift * 5, 3.5 + lift * 9)),
      Paint()..color = const Color(0xFF120D24).withValues(alpha: .26 - lift * .08),
    )
    ..drawPath(body, Paint()..color = paper);
  if (age > .12) _scorch(canvas, body, w, h, age);
  _curl(canvas, w, h, age, bend, paper);

  final big = ink.of(
    words.number,
    T.figureLarge.size((full.height * .37).clamp(26, 36)).tint(Hues.slipInk),
  );
  final red = Color.lerp(Hues.stampRed, const Color(0xFF7E1410), words.age)!;
  final wait = ink.of(
    words.minutes < 1 ? 'now' : '${words.minutes} min',
    T.figureSmall.size(13).weight(words.late ? 780 : 640).tint(words.late ? red : Hues.slipInkSoft),
  );
  // A long number makes room for the minutes beside it.
  final fit = math.min(1.0, (full.width - 22 - wait.width) / big.width);
  final k = mix(stub.height * .74 / big.height, fit, whole);
  final bigTop = mix((stub.height - big.height * k) / 2 + 1, 8, whole);
  canvas
    ..save()
    ..translate(mix(0, -w / 2 + 9 + big.width * fit / 2, whole), bigTop)
    ..scale(k);
  big.paint(canvas, Offset(-big.width / 2, 0));
  canvas.restore();

  // The dishes are only written on a ticket that is nearly at full size.
  if (whole > .75) _lines(canvas, words, ink, full, wait, 10 + big.height * fit);
  if (clip) paintClip(canvas, light);
  canvas.restore();
}

/// The dishes of the order, and beside the number how long it has waited.
void _lines(
  Canvas canvas,
  TicketWords words,
  TicketInk ink,
  Size size,
  TextPainter wait,
  double top,
) {
  const gap = 14.0;
  final w = size.width, h = size.height;
  wait.paint(canvas, Offset(w / 2 - wait.width - 8, top - wait.height - 5));
  final n = math.min(words.lines.length, math.max(1, ((h - 5 - top) / gap).floor()));
  for (var i = 0; i < n; i++) {
    final more = i == n - 1 && words.lines.length > n;
    final text = !more
        ? words.lines[i]
        : (n == 1 ? '${words.lines.length} dishes' : '+${words.lines.length - n + 1} more');
    ink
        .of(text, T.style(13, 650, width: 78, height: 1.05).tint(Hues.slipInk))
        .paint(canvas, Offset(-w / 2 + 9, top + i * gap));
  }
  if (words.allergy) paintWarning(canvas, Offset(w / 2 - 14, h - 14), 7);
  if (words.noted && !words.allergy) _scribble(canvas, Offset(w / 2 - 28, h - 11), Hues.stampRed);
}

/// The number at [t] on the way from [a] to [b], with 0 at [a] and 1 at [b].
double mix(double a, double b, double t) => a + (b - a) * t;

/// The outline of the ticket. The older it is, the more its lower edge waves.
Path _shape(double w, double h, double age, double bend) {
  final wave = age * 3.4;
  return Path()
    ..moveTo(-w / 2, 0)
    ..lineTo(w / 2, 0)
    ..quadraticBezierTo(w / 2 - age * 2.5, h * .55, w / 2 + bend, h - wave * .4)
    ..cubicTo(
      w * .2 + bend,
      h + wave,
      -w * .16 + bend,
      h - wave * 1.4,
      -w / 2 + bend,
      h + wave * .5,
    )
    ..quadraticBezierTo(-w / 2 + age * 3, h * .6, -w / 2, 0)
    ..close();
}

/// Brown creeps in from the lower edges.
void _scorch(Canvas canvas, Path body, double w, double h, double age) {
  canvas
    ..save()
    ..clipPath(body)
    ..clipRect(Rect.fromLTRB(-w, h * (.62 - .5 * age), w, h + 9));
  final burn = Paint()..style = PaintingStyle.stroke;
  for (final (wide, alpha) in const [(17.0, .16), (10.0, .26), (4.5, .55)]) {
    canvas.drawPath(
      body,
      burn
        ..strokeWidth = wide * (.35 + .65 * age)
        ..color = const Color(0xFF8A4A1C).withValues(alpha: alpha * age),
    );
  }
  canvas.restore();
}

/// The lower right corner lifts off and shows the back of the paper.
void _curl(Canvas canvas, double w, double h, double age, double bend, Color paper) {
  final c = 3 + 15 * age;
  if (c < 5) return;
  final corner = Offset(w / 2 + bend, h);
  final tip = corner + Offset(-c * 1.12, -c * 1.05);
  canvas
    ..drawPath(
      Path()
        ..moveTo(corner.dx + 3, h - c - 2)
        ..lineTo(corner.dx - c - 2, h + 4)
        ..lineTo(corner.dx + 5, h + 5)
        ..close(),
      Paint()..color = const Color(0x55301A20),
    )
    ..drawPath(
      Path()
        ..moveTo(corner.dx - .5, h - c * 1.1)
        ..quadraticBezierTo(tip.dx + c * .3, tip.dy, tip.dx, tip.dy + c * .15)
        ..quadraticBezierTo(tip.dx + c * .1, h - c * .3, corner.dx - c * 1.2, h + 1)
        ..close(),
      Paint()..color = Color.lerp(paper, KitchenLight.cream, .55)!,
    );
}

/// A squiggle in red pen. It says that the order has a note.
void _scribble(Canvas canvas, Offset at, Color color) => canvas.drawPath(
  Path()
    ..moveTo(at.dx, at.dy)
    ..relativeCubicTo(3, -7, 5, 5, 8, -1)
    ..relativeCubicTo(3, -5, 4, 4, 7, 0)
    ..relativeLineTo(4, -2),
  Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..color = color,
);

/// A red triangle with a bar and a dot: somebody is allergic to this.
void paintWarning(Canvas canvas, Offset c, double r) {
  final mark = Paint()
    ..strokeWidth = r * .26
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFFFFFFFF);
  canvas
    ..drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 1.08, c.dy + r * .85)
        ..lineTo(c.dx - r * 1.08, c.dy + r * .85)
        ..close(),
      Paint()
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFB3201A),
    )
    ..drawLine(c + Offset(0, -r * .35), c + Offset(0, r * .2), mark)
    ..drawCircle(c + Offset(0, r * .55), r * .14, mark);
}

/// The steel clip, seen from the front, its jaws at the origin.
void paintClip(Canvas canvas, KitchenLight light) => canvas
  ..drawRRect(
    RRect.fromLTRBR(-11, -7, 11, 6, const Radius.circular(3)),
    Paint()..color = light.on(KitchenLight.steelDeep),
  )
  ..drawRRect(
    RRect.fromLTRBR(-11, -7, 11, 2.5, const Radius.circular(3)),
    Paint()..color = light.on(KitchenLight.steel),
  )
  ..drawCircle(const Offset(0, -2.4), 2.1, Paint()..color = light.on(KitchenLight.steelDeep));
