import '../../../core/core.dart';

/// A button to hold for something that takes the button off the screen. It
/// waits for the finger to come up first, and says so.
class HoldThen extends StatefulWidget {
  const HoldThen({super.key, required this.label, required this.onDone, this.icon, this.color, this.ink});
  final String label;
  final VoidCallback onDone;
  final IconData? icon;
  final Color? color;
  final Color? ink;

  @override
  State<HoldThen> createState() => _HoldThenState();
}

class _HoldThenState extends State<HoldThen> {
  bool _down = false;
  bool _full = false;

  void _filled() {
    if (!_down) return widget.onDone();
    setState(() => _full = true);
  }

  void _up() {
    _down = false;
    if (_full) widget.onDone();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _down = true,
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: HoldButton(label: _full ? 'Now let go' : widget.label, holding: _full ? 'Now let go' : 'Keep holding', icon: widget.icon, color: widget.color, ink: widget.ink, onDone: _filled),
      );
}
