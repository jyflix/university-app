import 'package:flutter/rendering.dart' show RenderStack;

import '../../../core/core.dart';
import 'outpass_page.dart';

/// The route from a finished outpass form to the page of the new pass.
///
/// The page is first cut to the outline of the pad on the form, and then grows
/// until it fills the screen. It looks as if the sheet that is left on the pad
/// were the student's copy. Going back is that of any other page.
class CopyRoute extends MaterialPageRoute<void> {
  CopyRoute(Outpass pass, {required this.pad})
    : super(
        settings: RouteSettings(name: '${AppLink(LinkKind.outpass, pass.id)}'),
        builder: (_) => OutpassPage(pass.id, torn: true),
      );

  /// Where the pad lies on the screen, as found by [padOn]. When it is null the
  /// page only fades in.
  final Rect? pad;

  /// Finds the pad of the [SlipForm] below [context], by the [Binding] that runs
  /// along its top. Returns null when there is none.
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

  /// Keeps the form below from sliding away, because the page grows out of it.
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

/// Cuts the page to the top sheet of [pad] when [t] is 0, and shows all of it
/// when [t] is 1.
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
