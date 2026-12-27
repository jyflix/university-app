import 'dart:math' as math;

import '../../../core/core.dart';

/// Where things stand in the hall. All of it follows from how much room the
/// headline leaves.
@immutable
class HallPlan {
  HallPlan(this.size, this.clear, this.waiting)
    : floor = size.height - 50,
      room = size.height - 50 - clear;
  final Size size;
  final double clear;

  /// People in the queue.
  final int waiting;

  /// The line that people stand on, from the top.
  final double floor;

  /// From the headline to the floor.
  final double room;

  late final double person = math.min(room * .52, 148);
  late final double counterTop = floor - person * .46;
  late final double counterLeft = size.width * .6;

  /// Behind the counter, a little further back.
  late final Offset clerk = Offset(size.width * .88, floor - person * .08);

  /// In front of the counter.
  late final Offset served = Offset(size.width * .505, floor);
  late final Offset door = Offset(-person * .5, floor + 4);

  /// The queue, first in line on the right. They stand closer when many wait.
  Offset place(int i) {
    final gap = math.min(person * .52, (size.width * .33) / math.max(1, math.min(waiting, 5) - 1));
    return Offset(size.width * .345 - i * gap, floor - (i.isOdd ? person * .055 : 0));
  }

  /// The board with the number hangs between the clock and the clerk, where no
  /// head comes in front of it.
  late final double boardHeight = math.min(room * .34, 96);
  late final Offset board = Offset(size.width * .69, clear + 18 + boardHeight / 2 + 14);
  late final double dial = math.min(room * .27, size.width * .23);
  late final Offset dialAt = Offset(size.width * .27, clear + room * .05 + dial);
  late final Offset bell = Offset(counterLeft + size.width * .075, counterTop);

  @override
  bool operator ==(Object other) =>
      other is HallPlan && other.size == size && other.clear == clear && other.waiting == waiting;

  @override
  int get hashCode => Object.hash(size, clear, waiting);
}

/// The room behind the clock of the Clock Tower. The big dial is a window: the
/// sky shines through it, and seen from in here its hands go backwards.
class HallPainter extends CustomPainter {
  HallPainter(this.plan, this.light, this.now, this.dim);
  final HallPlan plan;
  final IndoorLight light;
  final DateTime now;
  final double dim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, floor = plan.floor;
    final fill = Paint();
    canvas.drawRect(Offset.zero & size, fill..color = light.wall(const Color(0xFFF6D9A8)));
    // Bricks where the plaster has gone.
    final brick = Paint()..color = light.wall(const Color(0xFFE9C189));
    final dice = Dice(4);
    for (var i = 0; i < 34; i++) {
      final row = dice.next(((floor - 20) / 15).floor());
      // None where the headline is.
      if (row * 15 > 84 && row * 15 < plan.clear + 6) continue;
      final x = (dice.next((w / 34).ceil()) + (row.isOdd ? .5 : 0.0)) * 34;
      canvas.drawRRect(
        RRect.fromLTRBR(x, row * 15.0, x + 31, row * 15.0 + 12, const Radius.circular(2)),
        brick,
      );
    }
    _dial(canvas);
    // Panelling, then the floor with its cream and green tiles.
    final panel = floor - plan.person * .4;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, panel, w, floor - 12),
        fill..color = light.wall(const Color(0xFF9C5A3A)),
      )
      ..drawRect(
        Rect.fromLTRB(0, panel, w, panel + 5),
        fill..color = light.wall(const Color(0xFFBC7650)),
      );
    for (var x = 10.0; x < w; x += 44) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, panel + 13, x + 32, floor - 20, const Radius.circular(3)),
        fill..color = light.wall(const Color(0xFF8A4C30)),
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(0, floor - 14, w, size.height),
      fill..color = light.wall(const Color(0xFFF4E8D2)),
    );
    final far = floor - 14;
    for (var row = 0; row < 3; row++) {
      final y0 = far + (size.height - far) * const [0.0, .22, .55][row],
          y1 = far + (size.height - far) * const [.22, .55, 1.0][row];
      double at(int i, double y) =>
          w / 2 + (i - 6) * (w / 9) * (.8 + .5 * (y - far) / (size.height - far));
      for (var i = row.isEven ? 0 : 1; i < 13; i += 2) {
        canvas.drawPath(
          Path()..addPolygon([
            Offset(at(i, y0), y0),
            Offset(at(i + 1, y0), y0),
            Offset(at(i + 1, y1), y1),
            Offset(at(i, y1), y1),
          ], true),
          fill..color = light.wall(const Color(0xFF6E8F86)),
        );
      }
    }
    _chains(canvas);
  }

  void _dial(Canvas canvas) {
    final c = plan.dialAt, r = plan.dial;
    final sky = SkyTone.at(now.hour + now.minute / 60, dim: dim);
    final fill = Paint();
    // The light it throws into the room.
    if (sky.night < .7) {
      canvas.drawCircle(
        c,
        r * 1.24,
        fill
          ..color = Color.lerp(
            sky.low,
            const Color(0xFFFFFFFF),
            .5,
          )!.withValues(alpha: .2 * (1 - sky.night)),
      );
    }
    canvas
      ..drawCircle(c, r * 1.1, fill..color = light.wall(const Color(0xFF7E4730)))
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(sky.middle, const Color(0xFFFFF6DF), .42)!,
              Color.lerp(sky.low, const Color(0xFFFFF6DF), .42)!,
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    final iron = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF3A2436);
    canvas
      ..drawCircle(c, r * .97, iron..strokeWidth = r * .05)
      ..drawCircle(c, r * .66, iron..strokeWidth = r * .025);
    Offset at(double turn, double far) =>
        c + Offset(math.sin(turn * math.pi * 2), -math.cos(turn * math.pi * 2)) * r * far;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(
        at(i / 12, i % 3 == 0 ? .7 : .75),
        at(i / 12, .9),
        iron..strokeWidth = r * (i % 3 == 0 ? .085 : .045),
      );
    }
    final minutes = now.minute / 60, hours = (now.hour % 12 + minutes) / 12;
    canvas
      ..drawLine(at(-hours, -.12), at(-hours, .48), iron..strokeWidth = r * .085)
      ..drawLine(at(-minutes, -.16), at(-minutes, .78), iron..strokeWidth = r * .05)
      ..drawCircle(c, r * .085, fill..color = const Color(0xFF3A2436));
  }

  /// What the board hangs from.
  void _chains(Canvas canvas) {
    final b = plan.board, h = plan.boardHeight;
    final chain = Paint()
      ..strokeWidth = 2
      ..color = light.wall(const Color(0xFF7A5A48));
    // They go up to a beam just under the words, not through them.
    final beam = plan.clear + 6;
    canvas.drawRect(
      Rect.fromLTRB(b.dx - h, beam - 5, plan.size.width, beam + 3),
      Paint()..color = light.wall(const Color(0xFF9C5A3A)),
    );
    for (final x in [-h * .55, h * .55]) {
      canvas.drawLine(Offset(b.dx + x, beam), Offset(b.dx + x, b.dy - h / 2), chain);
    }
  }

  @override
  bool shouldRepaint(HallPainter old) =>
      old.plan != plan || old.light != light || old.now != now || old.dim != dim;
}

/// The counter, painted apart from the room because the clerk stands between
/// the two.
class CounterPainter extends CustomPainter {
  CounterPainter(this.plan, this.light);
  final HallPlan plan;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final l = plan.counterLeft, t = plan.counterTop, w = size.width, foot = plan.floor + 9;
    final fill = Paint();
    canvas
      ..drawRect(Rect.fromLTRB(l + 7, t, w, foot), fill..color = light.on(const Color(0xFF2F7F74)))
      ..drawRect(
        Rect.fromLTRB(l + 7, foot - 7, w, foot),
        fill..color = light.on(const Color(0xFF1F5A54)),
      );
    final step = (w - l - 7) / 3;
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          l + 15 + i * step,
          t + 16,
          l + 7 + (i + 1) * step - 5,
          foot - 15,
          const Radius.circular(3),
        ),
        fill..color = light.on(const Color(0xFF3B9488)),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(l, t - 7, w + 8, t + 5, const Radius.circular(4)),
        fill..color = light.on(const Color(0xFFE3AC72)),
      )
      ..drawRect(Rect.fromLTRB(l + 7, t + 5, w, t + 8), fill..color = const Color(0x33100A1C));
    // A stack of buff files.
    for (var i = 0; i < 4; i++) {
      final y = t - 7 - i * 5.0;
      canvas.drawRRect(
        RRect.fromLTRBR(w - 44 + (i.isOdd ? 3 : 0), y - 5, w + 6, y, const Radius.circular(1.5)),
        fill..color = light.on(i.isOdd ? const Color(0xFFEFD8A9) : const Color(0xFFDDBB7E)),
      );
    }
  }

  @override
  bool shouldRepaint(CounterPainter old) => old.plan != plan || old.light != light;
}

/// A brass bell, with [ring] running from 0 to 1 after it was struck. It
/// stands on the origin.
void paintBell(Canvas canvas, double size, IndoorLight light, double ring) {
  final alive = ring > 0 && ring < 1;
  final fill = Paint();
  canvas
    ..drawRRect(
      RRect.fromLTRBR(-size * .5, -size * .14, size * .5, 0, Radius.circular(size * .05)),
      fill..color = light.on(const Color(0xFF6B3F22)),
    )
    ..save()
    ..translate(0, -size * .14)
    ..rotate(alive ? math.sin(ring * 44) * .1 * (1 - ring) : 0);
  final cup = Path()
    ..moveTo(-size * .42, 0)
    ..cubicTo(-size * .42, -size * .56, size * .42, -size * .56, size * .42, 0)
    ..close();
  canvas
    ..drawPath(cup, fill..color = light.on(const Color(0xFFF0B93A)))
    ..save()
    ..clipPath(cup)
    ..drawRect(
      Rect.fromLTRB(size * .08, -size, size, 0),
      fill..color = light.on(const Color(0xFFD2932A)),
    )
    ..drawOval(
      Rect.fromLTRB(-size * .28, -size * .36, -size * .14, -size * .12),
      fill..color = const Color(0x99FFFFFF),
    )
    ..restore()
    ..drawCircle(
      Offset(0, -size * (alive && ring < .12 ? .42 : .48)),
      size * .085,
      fill..color = light.on(const Color(0xFFD2932A)),
    )
    ..restore();
  if (!alive) return;
  final wave = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.6
    ..color = const Color(0xFFFFD96A).withValues(alpha: (1 - ring).clamp(0, 1));
  for (final i in const [0, 1]) {
    canvas
      ..drawArc(
        Rect.fromCircle(center: Offset(0, -size * .3), radius: size * (.62 + i * .2 + ring * .3)),
        -2.6,
        .7,
        false,
        wave,
      )
      ..drawArc(
        Rect.fromCircle(center: Offset(0, -size * .3), radius: size * (.62 + i * .2 + ring * .3)),
        -1.24,
        .7,
        false,
        wave,
      );
  }
}
