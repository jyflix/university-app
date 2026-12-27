import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'touch_room.dart';

/// Makes anything pressable. It gives a little under the finger and springs
/// back. Use it instead of `GestureDetector` for every tap target.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required Widget this.child,
    required this.onTap,
    this.onLongPress,
    this.give = .965,
    this.label,
    this.selected,
    this.tilt = false,
    this.hint,
  }) : builder = null;

  /// Rebuilds with how far it is pressed, 0 to 1, for type that stretches or
  /// colours that warm up under the finger.
  const Press.builder({
    super.key,
    required Widget Function(BuildContext context, double pressed) this.builder,
    required this.onTap,
    this.onLongPress,
    this.give = .965,
    this.label,
    this.selected,
    this.tilt = false,
    this.hint,
  }) : child = null;

  final Widget? child;
  final Widget Function(BuildContext context, double pressed)? builder;

  /// Null shows the child as disabled to assistive technology.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The scale while it is pressed, 1 being its full size.
  final double give;

  /// Spoken name, when the child has no readable text of its own.
  final String? label;

  /// What happens on tap, for screen readers, when the name does not say it.
  final String? hint;

  /// Whether a toggle or tab is on, for screen readers. Null for anything else.
  final bool? selected;

  /// Leans towards the finger, like a card on a desk.
  final bool tilt;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 420),
  );
  Offset _at = Offset.zero;
  bool _focused = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _down(TapDownDetails d) {
    final box = context.findRenderObject()! as RenderBox;
    _at = Offset(
      d.localPosition.dx / box.size.width * 2 - 1,
      d.localPosition.dy / box.size.height * 2 - 1,
    );
    if (!context.calm) _c.forward();
  }

  void _activate() {
    Buzz.tick(context);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return TouchRoom(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: widget.selected,
        label: widget.label,
        hint: widget.hint,
        child: FocusableActionDetector(
          enabled: enabled,
          mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _activate())},
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? _down : null,
            onTapUp: enabled ? (_) => _c.reverse() : null,
            onTapCancel: enabled ? () => _c.reverse() : null,
            onTap: enabled ? _activate : null,
            onLongPress: widget.onLongPress,
            dragStartBehavior: DragStartBehavior.down,
            child: AnimatedBuilder(
              animation: _c,
              child: widget.child,
              builder: (context, child) {
                final forward =
                    _c.status == AnimationStatus.forward || _c.status == AnimationStatus.completed;
                final t = forward
                    ? Curves.easeOut.transform(_c.value)
                    : 1 - Moves.bouncy.transform(1 - _c.value);
                final m = Matrix4.identity();
                if (widget.tilt && t != 0) {
                  m
                    ..setEntry(3, 2, .0012)
                    ..rotateX(-_at.dy * .09 * t)
                    ..rotateY(_at.dx * .09 * t);
                }
                m.scaleByDouble(1 - (1 - widget.give) * t, 1 - (1 - widget.give) * t, 1, 1);
                // The same widgets whether it is pressed or not. A child that
                // moves in the tree is built anew: what plays inside would
                // start again, and a button in a row would forget the finger
                // that is on it.
                return _ring(
                  Transform(
                    alignment: Alignment.center,
                    transform: m,
                    child: child ?? widget.builder!(context, t.clamp(0.0, 1.0)),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _ring(Widget child) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: _focused
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000),
              width: 2,
            ),
          )
        : const BoxDecoration(),
    child: child,
  );
}
