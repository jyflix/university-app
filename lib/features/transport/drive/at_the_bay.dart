import '../../../core/core.dart';

/// A rider who waits beside the bus at the Bus Bay. Once the driver lets them
/// on, they walk to the door and climb in.
class AtTheBay extends StatefulWidget {
  const AtTheBay(
    this.person, {
    super.key,
    required this.at,
    required this.door,
    required this.height,
    required this.tone,
    required this.late,
    required this.boards,
    required this.onIn,
    this.onTap,
  });
  final Person person;

  /// Where they wait, and where the step of the bus is.
  final Offset at;
  final Offset door;
  final double height;
  final SkyTone tone;

  /// Whether they joined the queue after the scene was opened. Then they walk up
  /// from the right instead of standing there from the start.
  final bool late;

  /// Whether they are on their way to the door.
  final bool boards;

  /// Called when they have reached the door and are in the bus.
  final VoidCallback onIn;
  final VoidCallback? onTap;

  @override
  State<AtTheBay> createState() => _AtTheBayState();
}

class _AtTheBayState extends State<AtTheBay> {
  late bool _here = !widget.late;

  @override
  void initState() {
    super.initState();
    if (!_here) afterFrame(this, () => setState(() => _here = true));
  }

  @override
  Widget build(BuildContext context) => SceneFigure(
    widget.person.face,
    at: widget.boards
        ? widget.door
        : (_here ? widget.at : widget.at + Offset(widget.height * 1.6, 0)),
    height: widget.height,
    seed: stableHash(widget.person.id),
    tone: widget.tone,
    leaves: widget.boards,
    onArrive: widget.boards ? widget.onIn : null,
    onTap: widget.boards ? null : widget.onTap,
    label: widget.boards
        ? '${widget.person.name} gets on'
        : '${widget.person.name} waits. Let them on',
  );
}
