import 'package:flutter/gestures.dart';

import '../../core/core.dart';

/// Takes a drag the moment a finger lands where [catches] says yes, so pulling
/// a kite or signing a slip never scrolls the page. Everywhere else the page
/// keeps its gestures.
class EagerDrag extends StatelessWidget {
  const EagerDrag({super.key, required this.child, this.catches, this.onStart, this.onMove, this.onEnd});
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
          _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
            _EagerPan.new,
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

class _EagerPan extends PanGestureRecognizer {
  bool Function(Offset at)? catches;

  @override
  bool isPointerAllowed(PointerEvent event) => (catches?.call(event.localPosition) ?? true) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
