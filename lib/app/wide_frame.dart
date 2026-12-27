import 'dart:math' as math;

import '../core/core.dart';

/// On a tablet the app keeps the width of a large phone and stands in the
/// middle, with flowers on both sides. On a phone this does nothing.
class WideFrame extends StatelessWidget {
  const WideFrame({super.key, required this.role, required this.child});

  /// Whose flowers they are: those of whoever is signed in, or was.
  final Role role;
  final Widget child;

  static const _width = 520.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width < 640) return child;
    final h = context.hues, look = RoleLook.of(role);
    final side = (media.size.width - _width) / 2;
    final r = math.max(side * 1.5, media.size.height * .3);
    Widget flower(double turn) => ExcludeSemantics(
      child: Transform.rotate(
        angle: turn * 2 * math.pi,
        child: Blossom(look.flower, size: r * 2, duration: const Duration(milliseconds: 1100)),
      ),
    );
    return AnimatedContainer(
      duration: context.calm ? Duration.zero : const Duration(milliseconds: 700),
      color: h.dark ? Color.lerp(look.field, h.ground, .82) : look.field,
      child: Stack(
        children: [
          Positioned(left: side * .3 - r, bottom: -r * .55, child: flower(.04)),
          Positioned(right: side * .3 - r, top: -r * .55, child: flower(.31)),
          Positioned(
            left: side,
            top: 0,
            bottom: 0,
            width: _width,
            child: MediaQuery(
              data: media.copyWith(size: Size(_width, media.size.height)),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF1C1030).withValues(alpha: .3), blurRadius: 60),
                  ],
                ),
                child: ClipRect(child: child),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
