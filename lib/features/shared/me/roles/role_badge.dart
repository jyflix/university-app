import '../../../../core/core.dart';

/// The sign of a role: its flower in one colour, and what it stands for in the
/// middle.
class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key, this.size = 52, required this.turn, this.also});
  final Role role;
  final double size;

  /// How far the petals are turned at a second of [Ambient], in radians. The
  /// sign in the middle stays upright.
  final double Function(double time) turn;

  /// What else turns them, such as the list they lie in.
  final Listenable? also;

  @override
  Widget build(BuildContext context) {
    final look = RoleLook.of(role), tones = Hues.of(role, Theme.brightnessOf(context));
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Sway(
            turn: turn,
            also: also,
            child: CustomPaint(size: Size.square(size), painter: _Petals(look.flower, tones.bloom)),
          ),
          Icon(look.icon, size: size * .44, color: tones.onBloom),
        ],
      ),
    );
  }
}

class _Petals extends CustomPainter {
  _Petals(this.flower, this.color);
  final BlossomSpec flower;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..translate(size.width / 2, size.height / 2)
    ..drawPath(blossomOutline(flower, size.width / 2, heart: .62), Paint()..color = color);

  @override
  bool shouldRepaint(_Petals old) => old.flower != flower || old.color != color;
}
