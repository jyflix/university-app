import 'dart:math' as math;

import '../../../../core/core.dart';
import 'gullak_art.dart';

/// Draws a gullak on its way, standing on the origin. [open] is how far the
/// window in its belly is cut, 0 to 1.
typedef DrawGullak = void Function(
  Canvas canvas,
  double h,
  double open,
  Color Function(Color) tone,
);

/// The place of a gullak that somebody else paints. One is on the desk in the
/// room, one on the wallet page, and the pot flies between the two.
class GullakSpot extends StatefulWidget {
  const GullakSpot({
    super.key,
    required this.tone,
    required this.onAway,
    this.draw,
    this.reach = double.infinity,
  });

  /// What the light in this place does to a colour.
  final Color Function(Color) tone;

  /// Says true when the pot leaves this place and false when it is back, so
  /// whoever paints it can leave it out.
  final ValueChanged<bool> onAway;

  /// The wallet page knows what the pot looks like with its coins.
  final DrawGullak? draw;

  /// How far the page can be scrolled with the pot still in view. Beyond that
  /// it stays, or it would fly out of the title bar.
  final double reach;

  @override
  State<GullakSpot> createState() => _GullakSpotState();
}

class _GullakSpotState extends State<GullakSpot> {
  bool _on = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final seen = TickerMode.valuesOf(context).enabled;
    // A tab out of sight lends its pot to nobody. Under the wallet page it
    // stays ready for the way back.
    if (ModalRoute.isCurrentOf(context) ?? true) _on = seen && !context.calm;
  }

  @override
  Widget build(BuildContext context) {
    final scroll = Scrollable.maybeOf(context)?.position;
    return ListenableBuilder(
      listenable: Listenable.merge([scroll]),
      builder: (_, pot) =>
          HeroMode(enabled: _on && (scroll?.pixels ?? 0) < widget.reach, child: pot!),
      child: Hero(
        tag: 'gullak',
        transitionOnUserGestures: context.heroesFollow,
        placeholderBuilder: (_, _, _) => _Away(widget.onAway),
        flightShuttleBuilder: (_, way, direction, from, to) {
          GullakSpot at(BuildContext c) => ((c.widget as Hero).child as _Stand).spot;
          final (desk, page) = direction == HeroFlightDirection.push
              ? (at(from), at(to))
              : (at(to), at(from));
          return CustomPaint(painter: _FlyingGullak(way, desk, page));
        },
        child: _Stand(widget),
      ),
    );
  }
}

/// Nothing to see, but it knows whose place this is.
class _Stand extends StatelessWidget {
  const _Stand(this.spot);
  final GullakSpot spot;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// In the tree for exactly as long as the pot is away.
class _Away extends StatefulWidget {
  const _Away(this.say);
  final ValueChanged<bool> say;

  @override
  State<_Away> createState() => _AwayState();
}

class _AwayState extends State<_Away> {
  @override
  void initState() {
    super.initState();
    widget.say(true);
  }

  // Not in dispose, which comes a frame late.
  @override
  void deactivate() {
    widget.say(false);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _FlyingGullak extends CustomPainter {
  _FlyingGullak(this.way, this.desk, this.page) : super(repaint: way);

  /// 0 on the desk, 1 on the wallet page.
  final Animation<double> way;
  final GullakSpot desk;
  final GullakSpot page;

  @override
  void paint(Canvas canvas, Size size) {
    final t = way.value;
    canvas
      ..save()
      ..translate(size.width / 2, size.height)
      ..rotate(math.sin(t * math.pi) * -.12);
    page.draw!(
      canvas,
      size.height / gullakSize(1).height,
      Curves.easeInOut.transform(((t - .3) / .7).clamp(0, 1)),
      (c) => Color.lerp(desk.tone(c), page.tone(c), t)!,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlyingGullak old) => old.way != way;
}
