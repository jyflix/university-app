import '../../../core/core.dart';
import 'hall_palette.dart';

/// Text in chalk. It has to lie in a [ChalkGrain] to look rubbed on.
class ChalkText extends StatelessWidget {
  const ChalkText(
    this.text, {
    super.key,
    this.size = 17,
    this.weight = 560,
    this.color = HallPalette.chalk,
    this.lines = 1,
    this.shrink = false,
    this.width = 98,
  });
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
    final style = T
        .style(size, weight, width: width, height: 1.14, track: size > 24 ? -.3 : 0)
        .tint(color);
    if (shrink) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, style: style),
      );
    }
    return Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, style: style);
  }
}

/// A piece of the board that is written on once per [id]. When the id changes a
/// duster wipes the old lines away, back along the upper half and forth along
/// the lower one, and the new ones are written.
class ChalkBoard extends StatefulWidget {
  const ChalkBoard({
    super.key,
    required this.id,
    required this.board,
    required this.child,
    this.lines = 3,
    this.quick = false,
  });

  /// What the board is about. Small changes under the same id just appear.
  final Object id;
  final Color board;
  final Widget child;

  /// Lines the writing is split into as it appears.
  final int lines;

  /// Wipes and writes faster, for boards that change often.
  final bool quick;

  @override
  State<ChalkBoard> createState() => _ChalkBoardState();
}

class _ChalkBoardState extends State<ChalkBoard> with TickerProviderStateMixin {
  late final _wipe = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.quick ? 620 : 980),
  );
  late final _write = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.quick ? 480 : 760),
  );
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
      return Stack(
        clipBehavior: Clip.none,
        children: [
          ChalkGrain(
            board: widget.board,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (old != null)
                  ExcludeSemantics(
                    child: ClipPath(clipper: NotWiped(t), child: old),
                  ),
                old != null
                    ? Opacity(opacity: 0, child: widget.child)
                    : ClipPath(
                        clipper: _write.value == 1
                            ? null
                            : _Written(Curves.easeInOutSine.transform(_write.value), widget.lines),
                        child: widget.child,
                      ),
              ],
            ),
          ),
          if (old != null)
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: DusterPainter(t))),
            ),
        ],
      );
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
