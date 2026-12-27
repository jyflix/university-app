import '../../../core/core.dart';
import '../pulse/clock/room_light.dart';
import 'desk_top.dart';
import 'press.dart';

/// Where the seal goes on a paper that is 346 wide: how far from its right and
/// lower edges, and how large.
typedef SealSpot = ({double right, double bottom, double size});

/// A paper on the registrar's desk with the press above it. Hold the press
/// until the gold is all the way round, let go, and the paper is sealed.
class SealTable extends StatefulWidget {
  const SealTable({
    super.key,
    required this.title,
    required this.above,
    required this.line,
    required this.below,
    required this.paper,
    required this.spot,
    required this.open,
    required this.sealed,
    required this.onSeal,
    required this.refuse,
    required this.onRefuse,
    required this.after,
    required this.children,
  });
  final String title;
  final String above;

  /// The headline once the paper is decided. Null while it waits for the seal.
  final String? line;
  final String below;

  /// Builds the paper, 346 wide. The key belongs on its seal, because the petals
  /// burst from there.
  final Widget Function(Key seal) paper;
  final SealSpot spot;

  /// Whether it can be sealed, and whether it was.
  final bool open, sealed;
  final VoidCallback onSeal;
  final String refuse;
  final VoidCallback onRefuse;

  /// What stands at the bottom instead of the two buttons when [open] is false.
  final Widget after;
  final List<Widget> children;

  @override
  State<SealTable> createState() => _SealTableState();
}

class _SealTableState extends State<SealTable> with TickerProviderStateMixin {
  late final _down = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
    reverseDuration: const Duration(milliseconds: 420),
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_feel);
  late final _away = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  final _seal = GlobalKey();
  bool _holding = false;
  bool _touched = false;

  /// Whether the press has been held long enough. Letting go now seals the
  /// paper.
  bool get _full => _down.value >= 1;

  @override
  void dispose() {
    _down.dispose();
    _away.dispose();
    super.dispose();
  }

  void _feel() {
    final touching = _down.value >= PressPainter.touch;
    if (touching != _touched) {
      _touched = touching;
      if (touching) Buzz.thud(context);
    }
    if (_full) Buzz.thud(context);
    if (_full && _holding) setState(() {});
  }

  void _press() {
    if (_away.value > 0) return;
    Buzz.tap(context);
    setState(() => _holding = true);
    // Holding is the gesture, so it takes its time even with little motion.
    _down.forward();
  }

  void _release() {
    if (!_holding) return;
    setState(() => _holding = false);
    _full ? _finish() : _down.reverse();
  }

  void _finish() {
    widget.onSeal();
    Buzz.tap(context);
    if (context.calm) {
      _away.value = 1;
    } else {
      _away.forward();
      Future.delayed(const Duration(milliseconds: 420), () {
        if (mounted && _seal.currentContext != null) {
          PetalBurst.fire(_seal.currentContext!, RoleLook.of(Role.admin).flower, count: 30);
        }
      });
    }
  }

  /// Seals the paper at once, for people who cannot hold the button.
  void _sealNow() {
    _down.value = 1;
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final light = RoomLight(now.hour + now.minute / 60, dark: context.hues.dark);
    const ink = Color(0xFFFFF4E2);
    return ScenePage(
      title: widget.title,
      ink: ink,
      edge: SceneEdge.flat,
      height: 200,
      picture: MediaQuery.sizeOf(context).height * .47,
      headline: SceneTitle(
        widget.line ?? (_full ? 'Let go' : (_holding ? 'Keep holding' : 'Ready for the seal')),
        above: widget.above,
        below: widget.below,
        ink: ink,
        size: 32,
      ),
      scene: (context, clear) => Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: DeskTopPainter(light, clear))),
          Positioned.fill(top: clear + 22, bottom: 14, left: 16, right: 16, child: _paper(context)),
        ],
      ),
      footer: !widget.open
          ? widget.after
          : Row(
              children: [
                Expanded(
                  flex: 2,
                  child: CampusButton(widget.refuse, tone: Tone.quiet, onTap: widget.onRefuse),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: _HoldBar(
                    label: _full ? 'Let go' : (_holding ? 'Keep holding' : 'Hold to seal'),
                    fill: _down,
                    onDown: _press,
                    onUp: _release,
                    onAll: _sealNow,
                  ),
                ),
              ],
            ),
      children: widget.children,
    );
  }

  /// The paper at its natural size, made to fit the desk.
  Widget _paper(BuildContext context) {
    const over = 30.0;
    final (:right, :bottom, :size) = widget.spot;
    return FittedBox(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 346,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.paper(_seal),
              if (widget.open || (widget.sealed && _down.value > 0))
                Positioned(
                  right: right - over,
                  bottom: bottom - over,
                  width: size + over * 2,
                  height: size + over * 2,
                  child: IgnorePointer(
                    ignoring: widget.sealed,
                    child: EagerDrag(
                      onStart: (_) => _press(),
                      onEnd: (_) => _release(),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: PressPainter(down: _down, away: _away, dark: context.hues.dark),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The button at the bottom that works the press as well, within reach of the
/// thumb. It fills up while it is held.
class _HoldBar extends StatelessWidget {
  const _HoldBar({
    required this.label,
    required this.fill,
    required this.onDown,
    required this.onUp,
    required this.onAll,
  });
  final String label;
  final Animation<double> fill;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Semantics(
      button: true,
      label: 'Seal it',
      onTap: onAll,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => onDown(),
        onPointerUp: (_) => onUp(),
        onPointerCancel: (_) => onUp(),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Corners.soft(Corners.control)),
          child: ColoredBox(
            color: h.bloom,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: fill,
                    builder: (context, _) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fill.value,
                      child: ColoredBox(color: Color.lerp(h.bloom, h.onBloom, .2)!),
                    ),
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: T.label.size(16).tint(h.onBloom),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of what the registrar looks up before sealing anything. [good] is
/// whether it speaks for the seal.
class SealCheck extends StatelessWidget {
  const SealCheck(this.good, this.text, {super.key});
  final bool good;
  final String text;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Icon(
              good ? Icons.check_circle_rounded : Icons.error_rounded,
              size: 22,
              color: good ? h.good : h.warn,
              semanticLabel: good ? 'In order' : 'Look at this',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: T.body)),
        ],
      ),
    );
  }
}
