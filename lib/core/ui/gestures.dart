import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/appear.dart';
import '../motion/motion.dart';

/// A button that has to be held, not tapped. For things that should never happen
/// by accident.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.label,
    required this.onDone,
    this.icon,
    this.color,
    this.ink,
    this.hold = const Duration(milliseconds: 1100),
    this.holding = 'Keep holding',
  });
  final String label;

  /// Shown while it fills.
  final String holding;
  final VoidCallback onDone;
  final IconData? icon;
  final Color? color;
  final Color? ink;
  final Duration hold;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin {
  // The time a finger has to stay is not decoration, so it remains the same on
  // phones that have animations switched off.
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: widget.hold,
        reverseDuration: const Duration(milliseconds: 260),
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        Buzz.thud(context);
        widget.onDone();
        _c.reverse();
      });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start([_]) {
    Buzz.tap(context);
    _c.forward();
  }

  void _stop([_]) {
    // The finger may come up after the button has done its work and is gone
    // from the screen.
    if (mounted && _c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final fill = widget.color ?? h.bloom;
    final ink = widget.ink ?? h.onBloom;
    return Semantics(
      button: true,
      label: widget.label,
      hint: 'Activate to confirm',
      onTap: () {
        Buzz.thud(context);
        widget.onDone();
      },
      child: ExcludeSemantics(
        child: Listener(
          onPointerDown: _start,
          onPointerUp: _stop,
          onPointerCancel: _stop,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              return Transform.scale(
                scale: 1 - .03 * Curves.easeOut.transform(math.min(1, t * 4)),
                child: CustomPaint(
                  painter: _FillPainter(t, fill, Color.lerp(fill, Colors.black, .3)!),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 58, minWidth: double.infinity),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon, color: ink),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              t > .02 ? widget.holding : widget.label,
                              textAlign: TextAlign.center,
                              style: T
                                  .style(16.5, 680, width: 102.0 + 12 * t, height: 1.1)
                                  .tint(ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  _FillPainter(this.t, this.color, this.deep);
  final double t;
  final Color color;
  final Color deep;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RSuperellipse.fromRectAndRadius(Offset.zero & size, const Radius.circular(19));
    canvas
      ..drawRSuperellipse(shape, Paint()..color = color)
      ..save()
      ..clipRSuperellipse(shape)
      ..drawCircle(
        size.center(Offset.zero),
        size.width * .56 * Curves.easeInOut.transform(t),
        Paint()..color = deep,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.t != t || old.color != color;
}

/// Drag the knob across to do it. For actions with a physical counterpart,
/// such as opening a barrier or starting a bus.
class SlideToAct extends StatefulWidget {
  const SlideToAct({
    super.key,
    required this.label,
    required this.onDone,
    this.icon = Icons.arrow_forward_rounded,
    this.color,
    this.ink,
    this.reset = true,
    this.busy = false,
  });
  final String label;
  final VoidCallback onDone;
  final IconData icon;
  final Color? color;
  final Color? ink;

  /// Springs back afterwards, ready for the next one.
  final bool reset;

  /// Whether the action is still running. The knob then waits at the end with a
  /// flower opening on it, and [label] should say what is going on.
  final bool busy;

  @override
  State<SlideToAct> createState() => _SlideToActState();
}

class _SlideToActState extends State<SlideToAct> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late bool _done = widget.busy;
  static const _knob = 50.0;

  @override
  void initState() {
    super.initState();
    if (widget.busy) _c.value = 1;
  }

  @override
  void didUpdateWidget(SlideToAct old) {
    super.didUpdateWidget(old);
    if (old.busy && !widget.busy) {
      _done = false;
      _c.animateBack(
        0,
        duration: context.motion(const Duration(milliseconds: 420)),
        curve: Moves.ease,
      );
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    Buzz.thud(context);
    widget.onDone();
    if (!widget.reset) return;
    Future<void>.delayed(const Duration(milliseconds: 520), () {
      if (!mounted || widget.busy) return;
      _done = false;
      _c.animateBack(0, curve: Moves.ease);
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final fill = widget.color ?? h.bloom, ink = widget.ink ?? h.onBloom;
    final flower = widget.busy && context.session.role != null
        ? RoleLook.of(context.session.role!).flower
        : null;
    return Semantics(
      button: true,
      enabled: !widget.busy,
      label: widget.label,
      onTap: widget.busy ? null : _finish,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final run = box.maxWidth - _knob - 10;
            return GestureDetector(
              onHorizontalDragUpdate: _done ? null : (d) => _c.value += d.delta.dx / run,
              onHorizontalDragEnd: _done
                  ? null
                  : (d) {
                      if (_c.value > .82 || (d.primaryVelocity ?? 0) > 900 && _c.value > .35) {
                        _c
                            .animateTo(1, duration: const Duration(milliseconds: 120))
                            .whenComplete(_finish);
                      } else {
                        _c.animateBack(
                          0,
                          duration: const Duration(milliseconds: 420),
                          curve: Moves.spring,
                        );
                      }
                    },
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final t = _c.value;
                  return Container(
                    width: double.infinity,
                    height: _knob + 10,
                    decoration: ShapeDecoration(
                      color: Color.alphaBlend(fill.withValues(alpha: .16 + .84 * t), h.paper),
                      shape: Corners.soft(21),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: _knob, right: 14),
                          child: Opacity(
                            opacity: (1 - t * 1.7).clamp(0, 1),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label.size(16.5).tint(h.ink),
                            ),
                          ),
                        ),
                        if (widget.busy)
                          Padding(
                            padding: const EdgeInsets.only(left: 14, right: _knob),
                            child: Appear(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.label.size(16.5).tint(ink),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 5 + run * t,
                          child: Transform.rotate(
                            angle: t * math.pi * 2,
                            child: Container(
                              width: _knob,
                              height: _knob,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                color: t > .98 ? ink : fill,
                                shape: Corners.soft(17),
                              ),
                              child: flower == null
                                  ? Icon(widget.icon, color: t > .98 ? fill : ink)
                                  : BlossomLoader(flower, size: 30, color: fill),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Takes a drag the moment a finger lands where [catches] says yes, so pulling
/// something in a scene never scrolls the page. Everywhere else the page keeps
/// its gestures.
class EagerDrag extends StatelessWidget {
  const EagerDrag({
    super.key,
    required this.child,
    this.catches,
    this.onStart,
    this.onMove,
    this.onEnd,
  });
  final Widget child;

  /// Whether a finger landing here belongs to the drag. Everywhere when null.
  final bool Function(Offset at)? catches;
  final ValueChanged<Offset>? onStart;
  final ValueChanged<DragUpdateDetails>? onMove;

  /// Called with the speed at release, in pixels a second.
  final ValueChanged<Offset>? onEnd;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    gestures: {
      EagerPan: GestureRecognizerFactoryWithHandlers<EagerPan>(
        EagerPan.new,
        (r) => r
          ..catches = catches
          ..dragStartBehavior = DragStartBehavior.down
          ..onStart = ((d) => onStart?.call(d.localPosition))
          ..onUpdate = onMove
          ..onEnd = ((d) => onEnd?.call(d.velocity.pixelsPerSecond))
          ..onCancel = (() => onEnd?.call(Offset.zero)),
      ),
    },
    child: child,
  );
}

/// The recogniser behind [EagerDrag]. It claims a finger as soon as it lands,
/// before a scrolling page can.
class EagerPan extends PanGestureRecognizer {
  /// Whether to claim a finger that lands at this point of the widget. Claims
  /// every finger when null.
  bool Function(Offset at)? catches;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      (catches?.call(event.localPosition) ?? true) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// Recognises a drag only when it goes down. A finger that moves up is left to
/// the page, which scrolls.
class PullDown extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved > 0 &&
      super.hasSufficientGlobalDistanceToAccept(pointerDeviceKind, deviceTouchSlop);
}
