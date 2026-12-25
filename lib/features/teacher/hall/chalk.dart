import 'dart:math' as math;
import 'dart:ui' show PointMode;

import '../../../core/core.dart';
import 'hall_palette.dart';

/// Text in chalk. It has to lie in a [ChalkGrain] to look rubbed on.
class ChalkText extends StatelessWidget {
  const ChalkText(this.text, {super.key, this.size = 17, this.weight = 560, this.color = HallPalette.chalk, this.lines = 1, this.shrink = false, this.width = 98});
  final String text;
  final double size;
  final double weight;
  final double width;
  final Color color;
  final int lines;

  /// One line that gets smaller to fit.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final style = T.style(size, weight, width: width, height: 1.14, track: size > 24 ? -.3 : 0).tint(color);
    if (shrink) return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(text, maxLines: 1, style: style));
    return Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, style: style);
  }
}

/// Lets the board show through whatever is written on it, the way chalk skips
/// over a rough surface.
class ChalkGrain extends StatelessWidget {
  const ChalkGrain({super.key, required this.board, required this.child});
  final Color board;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(foregroundPainter: _GrainPainter(board), child: child));
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.board);
  final Color board;

  static Size _for = Size.zero;
  static List<Offset> _dust = const [], _scratch = const [];

  static void _spread(Size size) {
    if (size == _for) return;
    _for = size;
    final d = math.Random(77);
    Offset any() => Offset(d.nextDouble() * size.width, d.nextDouble() * size.height);
    final n = (size.width * size.height / 26).round();
    _dust = [for (var i = 0; i < n; i++) any()];
    _scratch = [
      for (var i = 0; i < n ~/ 9; i++) ...[
        for (final o in [any()]) ...[o, o + Offset(3 + d.nextDouble() * 5, -1.6 - d.nextDouble() * 2)],
      ],
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    _spread(size);
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..color = board.withValues(alpha: .62)
      ..strokeWidth = 1.05;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawPoints(PointMode.points, _dust, p)
      ..drawPoints(PointMode.lines, _scratch, p..strokeWidth = .7)
      ..restore();
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.board != board;
}

/// A piece of the board that is written on once per [id]. When the id changes a
/// duster wipes the old lines away, back along the upper half and forth along
/// the lower one, and the new ones are written.
class ChalkBoard extends StatefulWidget {
  const ChalkBoard({super.key, required this.id, required this.board, required this.child, this.lines = 3, this.quick = false});

  /// What the board is about. Small changes under the same id just appear.
  final Object id;
  final Color board;
  final Widget child;

  /// Lines the writing is split into as it appears.
  final int lines;

  /// Half the time, for boards that change often.
  final bool quick;

  @override
  State<ChalkBoard> createState() => _ChalkBoardState();
}

class _ChalkBoardState extends State<ChalkBoard> with TickerProviderStateMixin {
  late final _wipe = AnimationController(vsync: this, duration: Duration(milliseconds: widget.quick ? 620 : 980));
  late final _write = AnimationController(vsync: this, duration: Duration(milliseconds: widget.quick ? 480 : 760));
  Widget? _old;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _write.value = 1 : _write.forward();
  }

  @override
  void didUpdateWidget(ChalkBoard was) {
    super.didUpdateWidget(was);
    if (was.id == widget.id) return;
    if (context.calm) {
      _write.value = 1;
      return;
    }
    // Still wiping: the newest words are written when the board is clean.
    if (_wipe.isAnimating) return;
    _old = was.child;
    _write.value = 0;
    Buzz.tap(context);
    _wipe.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || _wipe.value < 1) return;
      setState(() => _old = null);
      _write.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _wipe.dispose();
    _write.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_wipe, _write]),
        builder: (context, _) {
          final old = _old, t = _wipe.value;
          return Stack(clipBehavior: Clip.none, children: [
            ChalkGrain(
              board: widget.board,
              child: Stack(clipBehavior: Clip.none, children: [
                if (old != null) ExcludeSemantics(child: ClipPath(clipper: _NotWiped(t), child: old)),
                old != null
                    ? Opacity(opacity: 0, child: widget.child)
                    : ClipPath(clipper: _write.value == 1 ? null : _Written(Curves.easeInOutSine.transform(_write.value), widget.lines), child: widget.child),
              ]),
            ),
            if (old != null) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _DusterPainter(t)))),
          ]);
        },
      );
}

/// Lines appear one after another, each from the left.
class _Written extends CustomClipper<Path> {
  _Written(this.t, this.lines);
  final double t;
  final int lines;

  @override
  Path getClip(Size size) {
    final h = (size.height + 16) / lines;
    final path = Path();
    for (var i = 0; i < lines; i++) {
      final k = (t * lines - i).clamp(0.0, 1.0);
      if (k > 0) path.addRect(Rect.fromLTWH(-8, -8 + h * i, (size.width + 24) * k, h));
    }
    return path;
  }

  @override
  bool shouldReclip(_Written old) => old.t != t || old.lines != lines;
}

/// Where the duster is at [t] of its way: up from the ledge at the right end of
/// the board, there and back in one round stroke, and down again.
class _Stroke {
  _Stroke(Size size, this.t) {
    double between(double a, double b, double x) => Curves.easeInOut.transform(((x - a) / (b - a)).clamp(0, 1));
    u = ((t - .1) / .8).clamp(0, 1);
    held = between(0, .13, t) * (1 - between(.88, 1, t));
    final right = size.width - 20;
    x = right + (12 - right) * (1 - math.cos(u * math.pi * 2)) / 2;
    final y = size.height * (.22 + .54 * between(.38, .62, u));
    at = Offset.lerp(Offset(right, size.height + 2), Offset(x, y), held)!;
  }

  final double t;

  /// Along the round stroke, from 0 to 1.
  late final double u;

  /// 1 on the board, 0 on the ledge.
  late final double held;
  late final double x;
  late final Offset at;

  /// The edge that wipes runs ahead of the hand.
  static const _reach = 26.0;

  /// The parts of the board that are clean already: the upper half from the
  /// right, then the lower half from the left.
  List<Rect> clean(Size size) {
    final mid = size.height * .49, r = size.width + 90;
    if (u <= 0) return const [];
    return u < .5
        ? [Rect.fromLTRB(x - _reach, -20, r, mid)]
        : [Rect.fromLTRB(-20, -20, r, mid), Rect.fromLTRB(-20, mid, u >= 1 ? r : x + _reach, size.height + 20)];
  }
}

class _NotWiped extends CustomClipper<Path> {
  _NotWiped(this.t);
  final double t;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(-20, -20, size.width + 90, size.height + 20));
    for (final r in _Stroke(size, t).clean(size)) {
      path.addRect(r);
    }
    return path;
  }

  @override
  bool shouldReclip(_NotWiped old) => old.t != t;
}

/// A felt duster with a wooden back, the pale streaks it leaves, and the chalk
/// that falls from it.
class _DusterPainter extends CustomPainter {
  _DusterPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = _Stroke(size, t);
    final p = Paint();
    final fade = ((1 - t) / .3).clamp(0.0, 1.0);
    for (final r in s.clean(size)) {
      final band = Rect.fromLTRB(math.max(-6, r.left), math.max(-4, r.top), math.min(size.width, r.right), math.min(size.height + 4, r.bottom));
      if (band.width < 1) continue;
      p.color = HallPalette.chalk.withValues(alpha: .07 * fade);
      for (var i = 0; i < 3; i++) {
        final h = band.height / 3;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(band.left, band.top + h * i, band.width, h - (i.isEven ? 1.5 : 4)), const Radius.circular(6)), p);
      }
    }
    for (var i = 0; i < 12; i++) {
      final born = .14 + i * .062, age = t - born;
      if (age <= 0 || age > .24) continue;
      final from = _Stroke(size, born).at;
      p.color = HallPalette.chalk.withValues(alpha: .55 * (1 - age / .24));
      canvas.drawCircle(from + Offset((i * 37 % 40) - 20, 14 + age * 40 + age * age * 700), 1 + i % 3 * .4, p);
    }

    // Seen from the side on the ledge, from the back on the board.
    final k = s.held;
    const w = 58.0;
    final h = 20 + 16 * k;
    canvas
      ..save()
      ..translate(s.at.dx, s.at.dy)
      ..rotate(-math.sin(s.u * math.pi * 2) * .16 * k);
    Color seen(Color c) => c.withValues(alpha: math.min(t / .06, (1 - t) / .07).clamp(0, 1));
    final felt = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(6));
    final wood = RRect.fromLTRBR(-w / 2 + 3 * k, -h / 2 + 3 * k, w / 2 - 3 * k, h / 2 - 9 + 5 * k, const Radius.circular(5));
    canvas
      ..drawRRect(felt.shift(Offset(2 * k, 5 * k)), p..color = Colors.black.withValues(alpha: .2 * k))
      ..drawRRect(felt, p..color = seen(const Color(0xFF7A6FB5)))
      ..drawRRect(wood, p..color = seen(const Color(0xFFE2A667)))
      ..drawRRect(RRect.fromLTRBR(wood.left + 6, wood.top + 3, wood.right - 6, wood.top + 6.5, const Radius.circular(2)), p..color = seen(const Color(0xFFF6C88F)))
      ..restore();
  }

  @override
  bool shouldRepaint(_DusterPainter old) => old.t != t;
}
