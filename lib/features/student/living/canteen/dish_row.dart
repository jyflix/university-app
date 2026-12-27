import '../../../../core/core.dart';

/// One dish on the menu. Tapping it anywhere puts it on the tray.
class DishRow extends StatefulWidget {
  const DishRow(
    this.dish, {
    super.key,
    required this.onTray,
    required this.warns,
    required this.onAdd,
    required this.rule,
  });
  final Dish dish;

  /// How many of this dish are on the tray.
  final int onTray;

  /// What is in the dish that the student is allergic to.
  final List<String> warns;

  /// Called on a tap, with the place of the picture on the screen.
  final ValueChanged<Rect> onAdd;
  final bool rule;

  @override
  State<DishRow> createState() => _DishRowState();
}

class _DishRowState extends State<DishRow> {
  final _picture = GlobalKey();

  void _add() {
    final box = _picture.currentContext!.findRenderObject()! as RenderBox;
    widget.onAdd(box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final d = widget.dish;
    final out = d.soldOut || widget.onTray >= d.stock;
    return Press(
      onTap: out ? null : _add,
      give: .98,
      hint: 'Adds it to the tray',
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: widget.rule ? Border(bottom: BorderSide(color: h.line)) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              DishPicture(d.id, key: _picture, size: 96, faint: d.soldOut),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '${d.name} '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 3),
                              child: DietMark(d.diet),
                            ),
                          ),
                        ],
                      ),
                      style: T.lead.size(17.5).tint(d.soldOut ? h.inkSoft : h.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.small.tint(h.inkSoft),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Text(
                          Fmt.rupees(d.price),
                          style: T.figureSmall.size(17).tint(d.soldOut ? h.inkSoft : h.ink),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            d.soldOut
                                ? 'Sold out today'
                                : d.stock <= 12
                                ? '${d.minutes} min, only ${d.stock} left'
                                : '${d.minutes} min',
                            style: T.small.tint(h.inkSoft),
                          ),
                        ),
                      ],
                    ),
                    if (widget.warns.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.warning_rounded, size: 16, color: h.bad),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Has ${widget.warns.join(' and ').toLowerCase()}. You are allergic.',
                              style: T.small.weight(600).tint(h.bad),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (!d.soldOut) _Plus(count: widget.onTray, off: out),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plus sign, or the number on the tray once there is one.
class _Plus extends StatelessWidget {
  const _Plus({required this.count, required this.off});
  final int count;
  final bool off;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final on = count > 0;
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: context.motion(Moves.brisk),
        curve: Moves.ease,
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: ShapeDecoration(color: on ? h.bloom : h.bloomWash, shape: Corners.soft(16)),
        child: Swap(
          alignment: Alignment.center,
          child: on
              ? Text('$count', key: ValueKey(count), style: T.figure.size(20).tint(h.onBloom))
              : Icon(
                  Icons.add_rounded,
                  key: const ValueKey(0),
                  color: off ? h.inkFaint : h.bloomText,
                ),
        ),
      ),
    );
  }
}
