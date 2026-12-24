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
/// duster wipes the old lines away in one sweep and the new ones are written.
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
  late final _wipe = AnimationController(vsync: this, duration: Duration(milliseconds: widget.quick ? 430 : 820));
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
    // Wiped a second time before the first was done: carry on with what shows.
    _old ??= was.child;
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
  Widget build(BuildContext context) => ChalkGrain(
        board: widget.board,
        child: AnimatedBuilder(
          animation: Listenable.merge([_wipe, _write]),
          builder: (context, _) {
            final old = _old;
            final x = Curves.easeInOutCubic.transform(_wipe.value);
            return Stack(clipBehavior: Clip.none, children: [
              if (old != null) ExcludeSemantics(child: ClipRect(clipper: _RightOf(x), child: old)),
              old != null
                  ? Opacity(opacity: 0, child: widget.child)
                  : ClipPath(clipper: _write.value == 1 ? null : _Written(Curves.easeInOutSine.transform(_write.value), widget.lines), child: widget.child),
              if (old != null) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _DusterPainter(x)))),
            ]);
          },
        ),
      );
}

/// Shows only what the duster has not reached.
class _RightOf extends CustomClipper<Rect> {
  _RightOf(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(_DusterPainter.at(size, t), -20, size.width + 80, size.height + 20);

  @override
  bool shouldReclip(_RightOf old) => old.t != t;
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

/// A felt duster held upright, and the pale trail it leaves.
class _DusterPainter extends CustomPainter {
  _DusterPainter(this.t);
  final double t;

  static double at(Size size, double t) => -46 + (size.width + 130) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final x = at(size, t);
    final h = size.height + 18;
    final trail = Paint()..color = HallPalette.chalk.withValues(alpha: .07 * (1 - t * .5));
    for (var i = 0; i < 6; i++) {
      final y = -9 + h * i / 6;
      final from = -30 + (i * 37 % 60) * 1.0;
      canvas.drawRRect(RRect.fromLTRBR(from, y, math.max(from, x), y + h / 6 - (i.isEven ? 1.5 : 4), const Radius.circular(6)), trail);
    }
    canvas
      ..save()
      ..translate(x, size.height / 2 + math.sin(t * math.pi * 3) * 5)
      ..rotate(.07 + math.sin(t * math.pi * 3) * .05);
    final p = Paint();
    canvas
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(4, 6), width: 42, height: h), const Radius.circular(8)), p..color = Colors.black.withValues(alpha: .2))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 42, height: h), const Radius.circular(8)), p..color = const Color(0xFF7A6FB5))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 28, height: h - 10), const Radius.circular(6)), p..color = const Color(0xFFE2A667))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(-6, 0), width: 5, height: h - 26), const Radius.circular(3)), p..color = const Color(0xFFF6C88F))
      ..restore();
  }

  @override
  bool shouldRepaint(_DusterPainter old) => old.t != t;
}
