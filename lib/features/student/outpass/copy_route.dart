import 'package:flutter/rendering.dart' show RenderStack;

import '../../../core/core.dart';
import 'outpass_page.dart';

/// Opens a pass out of the pad it was just torn from. The sheet that is left on
/// the pad becomes your copy: the page grows from its edges, while the copy
/// slides up into its place.
class CopyRoute extends MaterialPageRoute<void> {
  CopyRoute(Outpass pass, {required this.pad})
    : super(
        settings: RouteSettings(name: '${AppLink(LinkKind.outpass, pass.id)}'),
        builder: (_) => OutpassPage(pass.id, torn: true),
      );

  /// Where the pad lies.
  final Rect? pad;

  /// The pad on the page below [context].
  static Rect? padOn(BuildContext context) {
    RenderBox? pad;
    void look(Element e) {
      if (pad != null) return;
      e.widget is Binding
          ? pad = e.findAncestorRenderObjectOfType<RenderStack>()
          : e.visitChildren(look);
    }

    context.visitChildElements(look);
    return pad == null
        ? null
        : pad!.localToGlobal(
                Offset.zero,
                ancestor: Navigator.of(context).context.findRenderObject(),
              ) &
              pad!.size;
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 480);

  /// The pad lies still.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Once open it behaves like any other page.
    if (animation.isCompleted || animation.status == AnimationStatus.reverse) {
      return super.buildTransitions(context, animation, secondaryAnimation, child);
    }
    final page = FadeTransition(
      opacity: CurveTween(curve: const Interval(0, .24)).animate(animation),
      child: child,
    );
    return pad == null || context.calm
        ? page
        : ClipRect(clipper: _Opening(pad!, animation), child: page);
  }
}

/// From the top sheet of the pad to the whole screen.
class _Opening extends CustomClipper<Rect> {
  _Opening(this.pad, this.t) : super(reclip: t);
  final Rect pad;
  final Animation<double> t;

  @override
  Rect getClip(Size size) => Rect.lerp(
    Rect.fromLTRB(pad.left, pad.top + 14, pad.right, pad.bottom),
    Offset.zero & size,
    Curves.easeInOutCubic.transform(t.value),
  )!;

  @override
  bool shouldReclip(_Opening old) => old.pad != pad || old.t != t;
}
