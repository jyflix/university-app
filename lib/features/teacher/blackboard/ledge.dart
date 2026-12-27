import '../../../core/core.dart';
import '../../shared/blackboard/drawing.dart';
import 'slate.dart';

/// The ledge under the board with everything to draw and to wipe with. What is
/// in the hand sticks up.
class ToolLedge extends StatelessWidget {
  const ToolLedge(this.slate, {super.key});
  final Slate slate;

  static const _names = {
    ChalkColor.white: 'White',
    ChalkColor.yellow: 'Yellow',
    ChalkColor.pink: 'Pink',
    ChalkColor.blue: 'Blue',
  };

  @override
  Widget build(BuildContext context) {
    final look = BoardLook.of(context);
    return SizedBox(
      height: 62,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: CustomPaint(painter: _PlankPainter(look))),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: slate,
              builder: (context, _) => Row(
                children: [
                  const SizedBox(width: 6),
                  for (final c in ChalkColor.values)
                    Expanded(
                      child: _Tool(
                        label: '${_names[c]} chalk',
                        held: !slate.duster && slate.chalk == c,
                        onTap: () => slate.take(c),
                        painter: (up) => _StickPainter(c.ink, up),
                      ),
                    ),
                  Expanded(
                    flex: 2,
                    child: _Tool(
                      label: 'Duster',
                      held: slate.duster,
                      onTap: slate.takeDuster,
                      painter: _FeltPainter.new,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({
    required this.label,
    required this.held,
    required this.onTap,
    required this.painter,
  });
  final String label;
  final bool held;
  final VoidCallback onTap;
  final CustomPainter Function(double up) painter;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    give: .9,
    label: label,
    selected: held,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: held ? 1 : 0),
      duration: context.motion(Moves.settle),
      curve: Moves.bouncy,
      builder: (_, up, _) =>
          CustomPaint(painter: painter(up), size: const Size(double.infinity, 62)),
    ),
  );
}

class _PlankPainter extends CustomPainter {
  const _PlankPainter(this.look);
  final BoardLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint(), w = size.width;
    canvas
      ..drawRRect(RRect.fromLTRBR(-3, 2, w + 3, 52, const Radius.circular(5)), p..color = look.wood)
      ..drawRRect(
        RRect.fromLTRBR(-3, 2, w + 3, 6, const Radius.circular(3)),
        p..color = look.woodLight,
      )
      ..drawRRect(
        RRect.fromLTRBR(4, 15, w - 4, 37, const Radius.circular(11)),
        p..color = Color.lerp(look.wood, look.woodDark, .55)!,
      )
      ..drawRRect(
        RRect.fromLTRBR(-3, 46, w + 3, 56, const Radius.circular(5)),
        p..color = look.woodDark,
      );
  }

  @override
  bool shouldRepaint(_PlankPainter old) => old.look != look;
}

/// A stick of chalk in the groove. In the hand it stands up.
class _StickPainter extends CustomPainter {
  _StickPainter(this.color, this.up);
  final Color color;
  final double up;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..translate(size.width / 2, 27 - 13 * up)
      ..rotate(-1.05 * up)
      ..drawRRect(
        RRect.fromLTRBR(-21, 2, 21, 9 + 3 * (1 - up), const Radius.circular(5)),
        p..color = const Color(0x33241030),
      )
      ..drawRRect(RRect.fromLTRBR(-21, -6, 21, 6, const Radius.circular(5)), p..color = color)
      ..drawRRect(
        RRect.fromLTRBR(-19, 1, 19, 5, const Radius.circular(3)),
        p..color = const Color(0x1F3A1D14),
      );
  }

  @override
  bool shouldRepaint(_StickPainter old) => old.up != up || old.color != color;
}

class _FeltPainter extends CustomPainter {
  _FeltPainter(this.up);
  final double up;

  @override
  void paint(Canvas canvas, Size size) => paintDuster(
    canvas,
    Offset(size.width / 2, 24 - 12 * up),
    held: up.clamp(0, 1),
    turn: -.16 * up,
  );

  @override
  bool shouldRepaint(_FeltPainter old) => old.up != up;
}
