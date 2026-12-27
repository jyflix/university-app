import '../../../core/core.dart';
import 'darts.dart';

/// Lays over a page and carries letters across it: a sheet folds itself into a
/// plane and flies from where it lay to somebody's face.
class Letters extends StatefulWidget {
  const Letters({super.key, required this.child});
  final Widget child;

  static LettersState of(BuildContext context) => context.findAncestorStateOfType<LettersState>()!;

  @override
  State<Letters> createState() => LettersState();
}

/// Sends the letters. Widgets on the page reach it with [Letters.of].
class LettersState extends State<Letters> {
  final _air = <Widget>[];

  static Rect _boxOf(BuildContext c, RenderObject in_) {
    final box = c.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero, ancestor: in_) & box.size;
  }

  /// Sends a sheet from the widget of [from] to the middle of the widget of
  /// [to], and calls [onDone] when it lands. With reduced motion nothing flies,
  /// and [onDone] is called at once.
  void send(
    BuildContext from,
    BuildContext to, {
    Color tone = const Color(0xFF93640E),
    required VoidCallback onDone,
  }) {
    if (context.calm) {
      onDone();
      return;
    }
    final here = context.findRenderObject()!;
    late final Widget flight;
    flight = Positioned.fill(
      key: UniqueKey(),
      child: PlaneFlight(
        from: _boxOf(from, here),
        to: _boxOf(to, here).center,
        tone: tone,
        onDone: () => _land(flight, onDone),
      ),
    );
    setState(() => _air.add(flight));
  }

  /// Sends one letter to many people: small planes leave [from] shortly after
  /// each other. [onLand] gets the place in [to] of each one that arrives. With
  /// reduced motion only [onDone] is called.
  void sendAll(
    BuildContext from,
    List<BuildContext> to, {
    required ValueChanged<int> onLand,
    required VoidCallback onDone,
  }) {
    if (context.calm || to.isEmpty) {
      onDone();
      return;
    }
    final here = context.findRenderObject()!;
    late final Widget flight;
    flight = Positioned.fill(
      key: UniqueKey(),
      child: Darts(
        from: _boxOf(from, here).center,
        to: [for (final c in to) _boxOf(c, here).center],
        onLand: (i) => i == null ? _land(flight, onDone) : onLand(i),
      ),
    );
    setState(() => _air.add(flight));
  }

  void _land(Widget flight, VoidCallback onDone) {
    if (!mounted) return;
    setState(() => _air.remove(flight));
    onDone();
  }

  @override
  Widget build(BuildContext context) =>
      Stack(fit: StackFit.expand, children: [widget.child, ..._air]);
}
