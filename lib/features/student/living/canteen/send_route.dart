import 'dart:math' as math;

import '../../../../core/core.dart';
import 'order_page.dart';
import 'tray_bar.dart';

/// The route from the menu to the page of the new order. The menu fades away, the
/// tray flies to the kitchen hatch, and the page appears around it.
class SendRoute extends MaterialPageRoute<void> {
  SendRoute(Order order, {required Size tray})
    : super(
        settings: RouteSettings(name: '${AppLink(LinkKind.order, order.id)}'),
        builder: (_) => OrderPage(order.id, tray: tray),
      );

  static const flight = Duration(milliseconds: 900);

  @override
  Duration get transitionDuration => flight;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  /// Keeps the menu from sliding away while it fades.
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
    Animation<double> part(double from, double to) =>
        CurveTween(curve: Interval(from, to, curve: Curves.easeOut)).animate(animation);
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: part(0, .15),
          child: ColoredBox(color: context.hues.ground),
        ),
        FadeTransition(opacity: part(.13, .36), child: child),
      ],
    );
  }
}

/// Marks the tray on the menu and the one in the kitchen as the same, so that it
/// flies from one to the other.
class FlyingTray extends StatelessWidget {
  const FlyingTray({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'canteen-tray',
    createRectTween: (from, to) => _Lift(begin: from, end: to),
    flightShuttleBuilder: (_, flight, _, _, to) => AnimatedBuilder(
      animation: flight,
      child: Material(type: MaterialType.transparency, child: (to.widget as Hero).child),
      builder: (_, tray) =>
          Transform.rotate(angle: math.sin(flight.value * math.pi) * -.045, child: tray),
    ),
    child: child,
  );
}

/// The way of the flying tray. It dips a little before it goes up, as if it had
/// a weight.
class _Lift extends RectTween {
  _Lift({super.begin, super.end});

  @override
  Rect? lerp(double t) =>
      Rect.lerp(begin, end, t)?.translate(0, 8 * math.sin(math.min(1, t * 6) * math.pi));
}

/// The tray as it was sent. It is laid out in the [size] it had on the menu and
/// then scaled, so it looks the same at any size.
class SentTray extends StatelessWidget {
  const SentTray(this.lines, {super.key, required this.size});
  final Map<String, int> lines;

  /// The size of the tray on the menu.
  final Size size;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.fromSize(size: size, child: TrayFace(lines, still: true)),
  );
}
