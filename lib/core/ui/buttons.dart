import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../campus/people.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import '../motion/press.dart';

/// What a button is for. It decides the colours.
enum Tone {
  /// The one main action of a screen, in the role's colour.
  bloom,

  /// Everything else.
  quiet,

  /// Text only.
  ghost,
  good,
  bad,
}

/// A button. Its letters stretch a little under the finger.
class CampusButton extends StatefulWidget {
  const CampusButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.tone = Tone.bloom,
    this.busy = false,
    this.wide = true,
    this.small = false,
  });

  /// Say what it does: `Send to the warden`, not `Submit`.
  final String label;

  /// Null disables it.
  final VoidCallback? onTap;
  final IconData? icon;
  final Tone tone;

  /// Shows a flower opening in place of the icon and ignores taps.
  final bool busy;

  /// Fills the width it is given.
  final bool wide;
  final bool small;

  @override
  State<CampusButton> createState() => _CampusButtonState();
}

class _CampusButtonState extends State<CampusButton> {
  /// The label at the last tap, kept for as long as a double tap takes.
  String? _said;
  Timer? _forget;

  @override
  void dispose() {
    _forget?.cancel();
    super.dispose();
  }

  /// Ignores a tap that comes right after another one if the label has changed in
  /// between. Otherwise a double tap would also do the next step.
  void _tap() {
    if (_said != null && _said != widget.label) return;
    _said = widget.label;
    _forget?.cancel();
    _forget = Timer(const Duration(milliseconds: 350), () => _said = null);
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final off = widget.onTap == null && !widget.busy;
    final (fill, ink) = switch (widget.tone) {
      Tone.bloom => (h.bloom, h.onBloom),
      Tone.quiet => (h.bloomWash, h.bloomText),
      Tone.ghost => (Colors.transparent, h.bloomText),
      Tone.good => (h.good, h.dark ? h.ground : Colors.white),
      Tone.bad => (h.bad, h.dark ? h.ground : Colors.white),
    };
    final person = context.session.role;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: off ? 0 : 1),
      duration: context.motion(const Duration(milliseconds: 220)),
      builder: (context, on, _) =>
          _button(context, Color.lerp(h.well, fill, on)!, Color.lerp(h.inkFaint, ink, on)!, person),
    );
  }

  Widget _button(BuildContext context, Color fill, Color ink, Role? person) {
    final CampusButton(:label, :icon, :busy, :wide, :small) = widget;
    final size = small ? 14.5 : 16.5;
    return Press.builder(
      onTap: busy || widget.onTap == null ? null : _tap,
      give: wide ? .975 : .95,
      builder: (context, t) => DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: Corners.soft(small ? 14 : 18)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? 42 : 54, minWidth: small ? 42 : 54),
          child: Padding(
            // A wide one has room to spare unless its words need it.
            padding: EdgeInsets.symmetric(horizontal: wide ? 11 : (small ? 14 : 20), vertical: 8),
            child: Row(
              mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy && person != null) ...[
                  BlossomLoader(RoleLook.of(person).flower, size: size * 1.4, color: ink),
                  SizedBox(width: small ? 7 : 9),
                ] else if (icon != null) ...[
                  Icon(icon, size: size * 1.28, color: ink),
                  SizedBox(width: small ? 7 : 9),
                ],
                Flexible(
                  // No wider than its longest line, so an icon stays close to
                  // the words.
                  child: Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    textWidthBasis: TextWidthBasis.longestLine,
                    overflow: TextOverflow.ellipsis,
                    style: T.style(size, 660, width: 102 + 9 * t, height: 1.12).tint(ink),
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

/// A round button with only an icon. [label] is what a screen reader says.
class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.fill,
    this.ink,
    this.size = 44,
    this.badge = 0,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? fill;
  final Color? ink;
  final double size;

  /// Shows a count when above zero.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: onTap,
      give: .88,
      label: badge > 0 ? '$label, $badge new' : label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: ShapeDecoration(color: fill ?? h.well, shape: const CircleBorder()),
            child: Icon(icon, size: size * .5, color: onTap == null ? h.inkFaint : ink ?? h.ink),
          ),
          Positioned(right: -3, top: -3, child: CountBadge(badge)),
        ],
      ),
    );
  }
}

/// A small count that pops when it grows. Hidden at zero.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.fill, this.ink});
  final int count;
  final Color? fill;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: count <= 0
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey(count),
                constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: ShapeDecoration(color: fill ?? h.bad, shape: const StadiumBorder()),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  textScaler: TextScaler.noScaling,
                  style: T
                      .style(12, 760, width: 88, height: 1)
                      .tint(ink ?? (h.dark ? h.ground : Colors.white)),
                ),
              ),
      ),
    );
  }
}
