import 'dart:math' as math;

import '../../../core/core.dart';
import 'hall_palette.dart';

/// The front of the picture: the wall with the green board, and the window
/// with the jacaranda outside. Everything that does not move.
class HallRoomPainter extends CustomPainter {
  HallRoomPainter({required this.palette, required this.boardBottom, required this.boardRight});
  final HallPalette palette;
  final double boardBottom;
  final double boardRight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = palette.wall);
    // Panelling between the board and the last bench.
    canvas.drawRect(Rect.fromLTRB(0, boardBottom + 5, w, size.height), p..color = palette.panel);
    p.color = Color.lerp(palette.panel, palette.wall, .55)!;
    for (var x = 24.0; x < w; x += 46) {
      canvas.drawRect(Rect.fromLTWH(x, boardBottom + 5, 2, size.height), p);
    }
    _board(canvas, p);
  }

  void _board(Canvas canvas, Paint p) {
    // The board runs off the top and the left of the screen.
    final frame = RRect.fromLTRBR(
      -20,
      -20,
      boardRight + 7,
      boardBottom + 7,
      const Radius.circular(9),
    );
    final board = RRect.fromLTRBR(-20, -20, boardRight, boardBottom, const Radius.circular(4));
    canvas
      ..drawRRect(frame, p..color = palette.frame)
      ..drawRRect(board, p..color = palette.board)
      ..save()
      ..clipRRect(board);
    // Cloudy patches where it was wiped before.
    final cloud = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = HallPalette.chalk.withValues(alpha: .028);
    final d = Dice(19);
    for (var i = 0; i < 9; i++) {
      final o = Offset(d.unit() * boardRight, d.unit() * boardBottom);
      cloud.strokeWidth = 22 + d.unit() * 26;
      canvas.drawPath(
        Path()
          ..moveTo(o.dx - 70, o.dy + 16)
          ..quadraticBezierTo(o.dx, o.dy - 26, o.dx + 84, o.dy + 8),
        cloud,
      );
    }
    canvas.restore();

    // The ledge, with two chalks left on it.
    final ledge = Rect.fromLTRB(-4, boardBottom, boardRight + 11, boardBottom + 7);
    canvas
      ..drawRect(ledge.translate(0, 4), p..color = Colors.black.withValues(alpha: .14))
      ..drawRRect(
        RRect.fromRectAndRadius(ledge, const Radius.circular(3)),
        p..color = palette.frameLight,
      );
    for (final (x, len, c) in [
      (boardRight * .62, 22.0, HallPalette.chalk),
      (boardRight * .73, 14.0, const Color(0xFFF3A9BE)),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, boardBottom - 3.6, len, 4.6),
          const Radius.circular(2.3),
        ),
        p..color = c,
      );
    }
  }

  @override
  bool shouldRepaint(HallRoomPainter old) =>
      old.palette != palette || old.boardBottom != boardBottom || old.boardRight != boardRight;
}

/// What you see through the tall window: the sky at this hour and a jacaranda.
class HallWindow extends StatelessWidget {
  const HallWindow({super.key, required this.hour, required this.palette});
  final double hour;
  final HallPalette palette;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _WindowPainter(hour, context.hues.dark ? .22 : 0, palette, Ambient.of(context)),
    ),
  );
}

class _WindowPainter extends CustomPainter {
  _WindowPainter(this.hour, this.dim, this.palette, this.time) : super(repaint: time);
  final double hour;
  final double dim;
  final HallPalette palette;
  final ValueNotifier<double> time;

  static Path _arch(Rect r) => Path()
    ..moveTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + r.width * .42)
    ..arcToPoint(
      Offset(r.right, r.top + r.width * .42),
      radius: Radius.elliptical(r.width / 2, r.width * .42),
    )
    ..lineTo(r.right, r.bottom)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    final r = Offset.zero & size;
    final pane = r.deflate(5);
    canvas
      ..drawPath(_arch(r), Paint()..color = palette.frameLight)
      ..save()
      ..clipPath(_arch(pane))
      ..drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone.top, tone.middle, tone.low],
          ).createShader(r),
      );
    paintCloud(
      canvas,
      Offset(size.width * .1 + math.sin(time.value * .05) * 6, size.height * .3),
      46,
      Colors.white.withValues(alpha: .7 - tone.night * .55),
    );
    canvas.drawPath(
      hillPath(size, size.height * .78, rise: 12, seed: 4),
      Paint()..color = tone.haze(const Color(0xFF6FA37A), .35),
    );
    paintGulmohar(
      canvas,
      Offset(size.width * .72, size.height + 8),
      size.height * .86,
      tone,
      time: time.value,
      seed: 5,
      flower: const Color(0xFF8B6CE8),
    );
    // Three petals on their way down.
    final petal = Paint()..color = tone.on(const Color(0xFFB9A2F5));
    for (var i = 0; i < 3; i++) {
      final t = (time.value * .09 + i * .37) % 1;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            size.width * (.35 + .2 * i) + math.sin(t * 9 + i) * 7,
            size.height * (.3 + .75 * t),
          ),
          width: 4.6,
          height: 3,
        ),
        petal,
      );
    }
    canvas.restore();
    final bar = Paint()
      ..color = palette.frameLight
      ..strokeWidth = 3.4;
    canvas
      ..drawLine(Offset(size.width / 2, 4), Offset(size.width / 2, size.height - 3), bar)
      ..drawLine(Offset(3, size.height * .52), Offset(size.width - 3, size.height * .52), bar)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-5, size.height - 6, size.width + 10, 8),
          const Radius.circular(3),
        ),
        Paint()..color = palette.benchTop,
      );
  }

  @override
  bool shouldRepaint(_WindowPainter old) =>
      old.hour != hour || old.dim != dim || old.palette != palette;
}

/// Light falling from the window across the benches.
class WindowLight extends CustomPainter {
  WindowLight({required this.from, required this.strength, required this.color, required this.time})
    : super(repaint: time);

  /// The window it falls through.
  final Rect from;
  final double strength;
  final Color color;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    // Thin, or a face in the light looks like one that is not marked yet.
    final p = Paint()..color = color.withValues(alpha: .055 * strength);
    final reach = size.height - from.top;
    for (final (a, b) in const [(0.0, .46), (.54, 1.0)]) {
      final l = from.left + from.width * a, r = from.left + from.width * b;
      final beam = Path()
        ..moveTo(l, from.bottom)
        ..lineTo(r, from.bottom)
        ..lineTo(r - reach * .72, size.height)
        ..lineTo(l - reach * .92, size.height)
        ..close();
      canvas.drawPath(beam, p);
    }
    // Chalk dust that never quite settles.
    p.color = color.withValues(alpha: .5 * strength);
    for (var i = 0; i < 16; i++) {
      final t = (time.value * (.012 + i % 5 * .003) + i * .173) % 1;
      final x =
          from.left +
          from.width * (i * .37 % 1) -
          (from.bottom + reach * t - from.top) * .8 +
          math.sin(time.value * .5 + i) * 7;
      canvas.drawCircle(
        Offset(x + reach * .1, from.bottom + (size.height - from.bottom) * t),
        .8 + i % 3 * .45,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(WindowLight old) =>
      old.from != from || old.strength != strength || old.color != color;
}

/// The teacher's desk at the bottom edge: the register, a glass of chai and a
/// sprig from the tree outside.
class TeacherDeskPainter extends CustomPainter {
  TeacherDeskPainter(this.palette, {required this.open, this.bare = false});
  final HallPalette palette;

  /// The register lies open, 1, while it is being taken, and shut, 0, after.
  final double open;

  /// Nothing on it but the register, to keep the front bench readable.
  final bool bare;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    final top = h * .52;
    canvas
      ..drawRect(Rect.fromLTRB(0, top - 3, w, h), p..color = Colors.black.withValues(alpha: .12))
      ..drawRect(Rect.fromLTRB(0, top, w, h), p..color = palette.desk)
      ..drawRect(Rect.fromLTRB(0, top, w, top + 4), p..color = palette.deskEdge);
    _register(canvas, Offset(w * .5, top + (bare ? 16 : 5)), p);
    if (bare) return;
    _chai(canvas, Offset(w * .1, top + 7), p);
    _sprig(canvas, Offset(w * .91, top + 7), p, h);
  }

  void _register(Canvas canvas, Offset at, Paint p) {
    final buff = Paper.buff.day, inside = Color.lerp(buff, const Color(0xFF6B3E30), .35)!;
    // One half of the book. It reaches [s] of its width away from the spine and
    // its outer edge is [up] above the desk.
    Path half(double s, {double up = 0, double rim = 0}) => Path()
      ..moveTo(0, 1 + rim)
      ..quadraticBezierTo(s * 20, -5 - up * .6 + rim, s * (42 + rim), -.5 - up + rim)
      ..lineTo(s * (38 + rim), -11 - up)
      ..quadraticBezierTo(s * 18, -14 - up * .6, 0, -8)
      ..close();
    final turn = math.cos(math.pi * open), up = math.sin(math.pi * open) * 30;
    canvas
      ..save()
      ..translate(at.dx - 21 * (1 - open), at.dy)
      ..drawPath(half(1, rim: 3), p..color = inside)
      ..drawPath(half(1), p..color = const Color(0xFFF1E9D6))
      // The cover, with the first page on its inside.
      ..translate(0, -4 * (1 - open))
      ..drawPath(half(turn, up: up, rim: 3), p..color = turn > 0 ? buff : inside);
    if (turn < 0) canvas.drawPath(half(turn, up: up), p..color = const Color(0xFFFFFDF4));
    canvas
      ..drawPath(
        Path()..addPolygon([
          const Offset(-2.5, 4),
          const Offset(3.5, 3.5),
          const Offset(3, -9),
          const Offset(-2, -8.5),
        ], true),
        p..color = const Color(0xFFB3382B),
      )
      ..restore();
  }

  void _chai(Canvas canvas, Offset at, Paint p) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..drawPath(
        Path()
          ..moveTo(-8, -20)
          ..lineTo(8, -20)
          ..lineTo(5.6, 1)
          ..lineTo(-5.6, 1)
          ..close(),
        p..color = const Color(0xFFFFFFFF).withValues(alpha: .42),
      )
      ..drawPath(
        Path()
          ..moveTo(-7.2, -14.5)
          ..lineTo(7.2, -14.5)
          ..lineTo(5.2, -.6)
          ..lineTo(-5.2, -.6)
          ..close(),
        p..color = const Color(0xFFC07A3E),
      )
      ..drawRect(const Rect.fromLTWH(-7.2, -14.5, 14.4, 2), p..color = const Color(0xFFE0A66B))
      ..restore();
  }

  void _sprig(Canvas canvas, Offset at, Paint p, double h) {
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF4F8A55);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(h < 45 ? .78 : 1);
    final heads = <Offset>[];
    for (final (dx, dy) in const [(-13.0, -25.0), (-4.0, -33.0), (8.0, -29.0), (1.0, -22.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(0, -4)
          ..quadraticBezierTo(dx * .2, dy * .6, dx, dy),
        stem,
      );
      heads.add(Offset(dx, dy));
    }
    for (final o in heads) {
      for (var i = 0; i < 5; i++) {
        final a = i * math.pi * 2 / 5 + o.dx;
        canvas.drawCircle(
          o + Offset(math.cos(a), math.sin(a)) * 3.1,
          2.7,
          p..color = i.isEven ? const Color(0xFF8B6CE8) : const Color(0xFFA78CF2),
        );
      }
      canvas.drawCircle(o, 1.5, p..color = const Color(0xFFFFE6A8));
    }
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -12, 13, 13), const Radius.circular(3)),
        p..color = const Color(0xFFBFE0E8).withValues(alpha: .8),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -7, 13, 8), const Radius.circular(3)),
        p..color = const Color(0xFF8FC3CF).withValues(alpha: .8),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(TeacherDeskPainter old) =>
      old.palette != palette || old.open != open || old.bare != bare;
}
