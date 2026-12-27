import '../../../core/core.dart';

/// A rider beside the bus at the Bus Bay. Let on, they walk to the door and
/// climb in. Whoever comes later walks up from the right.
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

  /// They were not here when the picture was opened.
  final bool late;
  final bool boards;

  /// They are in the bus now.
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
