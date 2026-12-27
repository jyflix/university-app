import 'dart:math' as math;

import '../../../../core/core.dart';

/// Rips a ticket in two when [torn] turns true. The halves fall away in front
/// of everything else on the page.
class TornTicket extends StatefulWidget {
  const TornTicket({super.key, required this.torn, required this.onTorn, required this.child});
  final bool torn;
  final VoidCallback onTorn;
  final Widget child;

  @override
  State<TornTicket> createState() => _TornTicketState();
}

class _TornTicketState extends State<TornTicket> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  OverlayEntry? _falling;

  /// Puts the two halves in an overlay above the page, exactly where the ticket
  /// lies.
  void _lift() {
    final overlay = Overlay.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final at =
        box.localToGlobal(Offset.zero, ancestor: overlay.context.findRenderObject()) & box.size;
    _falling = OverlayEntry(
      builder: (_) => Positioned.fromRect(
        rect: at,
        child: IgnorePointer(
          child: ExcludeSemantics(child: _Halves(_c, child: widget.child)),
        ),
      ),
    );
    overlay.insert(_falling!);
  }

  @override
  void didUpdateWidget(TornTicket old) {
    super.didUpdateWidget(old);
    if (!widget.torn || old.torn) return;
    Buzz.thud(context);
    if (context.calm) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onTorn());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(_lift);
        _c.forward().whenComplete(widget.onTorn);
      });
    }
  }

  @override
  void dispose() {
    _falling?.remove();
    _falling?.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Visibility.maintain(visible: _falling == null, child: widget.child);
}

class _Halves extends StatelessWidget {
  const _Halves(this.tear, {required this.child});
  final Animation<double> tear;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: tear,
    child: child,
    builder: (context, child) {
      final t = tear.value;
      final part = Curves.easeOut.transform((t / .35).clamp(0, 1));
      final fall = Curves.easeIn.transform(((t - .25) / .75).clamp(0, 1));
      Widget half(double side) => Opacity(
        opacity: 1 - Curves.easeIn.transform(((t - .6) / .4).clamp(0, 1)),
        child: Transform.translate(
          offset: Offset(side * (13 * part + 34 * fall), 240 * fall),
          child: Transform.rotate(
            angle: side * (.05 * part + .34 * fall),
            child: ClipPath(
              clipper: _Half(left: side < 0),
              child: child,
            ),
          ),
        ),
      );
      return Stack(children: [half(-1), half(1)]);
    },
  );
}

class _Half extends CustomClipper<Path> {
  const _Half({required this.left});
  final bool left;

  @override
  Path getClip(Size size) {
    final far = left ? -60.0 : size.width + 60;
    final p = Path()..moveTo(far, -60);
    const n = 16;
    for (var i = 0; i <= n; i++) {
      p.lineTo(
        size.width * .52 + math.sin(i * 2.3) * 5 + (i.isEven ? 4 : -4),
        -60 + (size.height + 120) * i / n,
      );
    }
    return p
      ..lineTo(far, size.height + 60)
      ..close();
  }

  @override
  bool shouldReclip(_Half old) => old.left != left;
}
