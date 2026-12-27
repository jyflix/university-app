import '../../../core/core.dart';

/// How many of each dish are still to be made, over all tickets. The cook can
/// make six dosas from four tickets in one go.
class OpenDishes extends StatelessWidget {
  const OpenDishes({super.key});

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final open = <String, int>{};
    for (final o in canteen.rail.where((o) => o.status != OrderStatus.ready)) {
      o.lines.forEach((id, n) => open[id] = (open[id] ?? 0) + n);
    }
    if (open.isEmpty) return const SizedBox.shrink();
    final list = open.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('To make'),
        LayoutBuilder(
          builder: (context, box) {
            final wide = (box.maxWidth - 14) / 2;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final e in list)
                  Glide(
                    key: ValueKey(e.key),
                    child: SizedBox(
                      width: wide,
                      child: MergeSemantics(
                        child: Row(
                          children: [
                            DishPicture(e.key, size: 50),
                            const SizedBox(width: 10),
                            RollingNumber(e.value, style: T.figureLarge.size(34)),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                canteen.dish(e.key).name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: T.small.weight(560).tint(h.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
