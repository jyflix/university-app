import '../../../core/core.dart';
import 'drawing.dart';

/// The blackboard of a class, in its frame. Once it is on the screen it draws
/// itself the way it was drawn in class. A tap draws it again.
class BoardView extends StatefulWidget {
  const BoardView(this.board, {super.key, this.wiped = false});
  final Blackboard board;

  /// Whether the board in the room has been wiped. The duster is shown going
  /// over it first, then the drawing comes back all the same.
  final bool wiped;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with TickerProviderStateMixin, InView, InSight {
  late Drawing _drawing = Drawing(widget.board.marks);
  late final _way = AnimationController(
    vsync: this,
    duration: _drawing.time,
    value: widget.wiped ? 1 : 0,
  );
  late final _wipe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));

  @override
  void sighted() {
    if (context.calm) {
      _way.value = 1;
    } else if (widget.wiped) {
      _wipe.forward().whenCompleteOrCancel(() {
        if (mounted && _wipe.isCompleted) _way.forward(from: 0);
      });
    } else {
      _way.forward();
    }
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    if (old.board == widget.board) return;
    _drawing = Drawing(widget.board.marks);
    _way.duration = _drawing.time;
    if (!context.calm && _way.value > 0) _way.forward(from: 0);
  }

  @override
  void dispose() {
    _way.dispose();
    _wipe.dispose();
    super.dispose();
  }

  void _again() {
    if (_wipe.isAnimating) return;
    context.calm ? _way.value = 1 : _way.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final look = BoardLook.of(context);
    final words = widget.board.words;
    return Press(
      onTap: _again,
      give: .985,
      label: 'Blackboard. ${widget.board.title}.${words.isEmpty ? '' : ' $words.'}',
      hint: 'Draws it again',
      child: BoardFrame(
        look: look,
        heading: AnimatedBuilder(
          animation: Listenable.merge([_way, _wipe]),
          builder: (_, child) => _wipe.isAnimating
              ? child!
              : ClipRect(
                  clipper: _Written((_way.value * _drawing.time.inMilliseconds / 620).clamp(0, 1)),
                  child: child,
                ),
          child: BoardHeading(widget.board.title),
        ),
        corner: const Icon(Icons.replay_rounded, size: 21, color: Color(0xB3FFF4E2)),
        over: AnimatedBuilder(
          animation: _wipe,
          builder: (_, _) => _wipe.isAnimating
              ? CustomPaint(painter: DusterPainter(_wipe.value, rows: 3, scale: 1.7))
              : const SizedBox(),
        ),
        child: AnimatedBuilder(
          animation: _wipe,
          builder: (_, child) => ClipPath(
            clipper: _wipe.isAnimating ? NotWiped(_wipe.value, rows: 3) : null,
            child: child,
          ),
          child: RepaintBoundary(
            child: CustomPaint(painter: _DrawingPainter(_drawing, _way), size: Size.infinite),
          ),
        ),
      ),
    );
  }
}

/// Uncovers the heading from the left, as if it were being written.
class _Written extends CustomClipper<Rect> {
  _Written(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * t, size.height);

  @override
  bool shouldReclip(_Written old) => old.t != t;
}

class _DrawingPainter extends CustomPainter {
  _DrawingPainter(this.drawing, this.way) : super(repaint: way);
  final Drawing drawing;
  final Animation<double> way;

  @override
  void paint(Canvas canvas, Size size) {
    final t = way.value;
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / Blackboard.wide);
    drawing.paint(canvas, t >= 1 ? double.infinity : t * drawing.length);
  }

  @override
  bool shouldRepaint(_DrawingPainter old) => old.drawing != drawing;
}

/// The heading of a board, in chalk.
class BoardHeading extends StatelessWidget {
  const BoardHeading(this.text, {super.key});
  final String text;

  static final style = T.style(20, 660, width: 100, height: 1.12).tint(ChalkColor.white.ink);

  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
}

/// The wood around a board, a line for the heading, room for the drawing, and
/// the ledge below.
class BoardFrame extends StatelessWidget {
  const BoardFrame({
    super.key,
    required this.look,
    required this.heading,
    required this.child,
    this.corner,
    this.over,
    this.ledge,
  });
  final BoardLook look;
  final Widget heading;
  final Widget child;

  /// Stands at the end of the heading.
  final Widget? corner;

  /// Lies over the whole board and its ledge.
  final Widget? over;

  /// Replaces the small ledge with its bits of chalk.
  final Widget? ledge;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: look.wood, width: 7),
                  left: BorderSide(color: look.wood, width: 7),
                  right: BorderSide(color: look.wood, width: 7),
                ),
              ),
              child: CustomPaint(
                painter: SlatePainter(look),
                child: ChalkGrain(
                  board: look.slate,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 10, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(alignment: Alignment.centerLeft, child: heading),
                              ),
                              if (corner != null) ...[const SizedBox(width: 10), corner!],
                            ],
                          ),
                        ),
                        AspectRatio(aspectRatio: Blackboard.wide / Blackboard.high, child: child),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (over != null) Positioned.fill(child: IgnorePointer(child: over)),
          ],
        ),
        ledge ?? SizedBox(height: 17, child: CustomPaint(painter: _LedgePainter(look))),
      ],
    ),
  );
}

/// The narrow ledge with what is left of the chalk.
class _LedgePainter extends CustomPainter {
  const _LedgePainter(this.look);
  final BoardLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint(), w = size.width;
    canvas
      ..drawRRect(RRect.fromLTRBR(-3, 2, w + 3, 13, const Radius.circular(3)), p..color = look.wood)
      ..drawRRect(
        RRect.fromLTRBR(-3, 2, w + 3, 5.5, const Radius.circular(2)),
        p..color = look.woodLight,
      )
      ..drawRRect(
        RRect.fromLTRBR(-3, 10, w + 3, 15, const Radius.circular(3)),
        p..color = look.woodDark,
      );
    for (final (i, c) in ChalkColor.values.indexed) {
      final x = 26.0 + i * 27;
      canvas.drawRRect(
        RRect.fromLTRBR(x, -3, x + const [20, 14, 17, 11][i], 3, const Radius.circular(2.5)),
        p..color = c.ink,
      );
    }
    paintDuster(canvas, Offset(w - 46, -4), held: 0, scale: .62);
  }

  @override
  bool shouldRepaint(_LedgePainter old) => old.look != look;
}
