import 'package:flutter/widgets.dart';

import '../campus/link.dart';
import '../design/theme.dart';
import '../motion/appear.dart';
import '../motion/glide.dart';
import '../motion/press.dart';
import '../ui/links.dart';
import '../ui/rows.dart';
import 'paper_route.dart';

/// Slips one below the other under a heading, each opening its own page. With
/// no [items] there is nothing at all, not even the heading.
class SlipList extends StatelessWidget {
  const SlipList(this.kind, this.items, {super.key, required this.title, this.top = Gap.section});

  /// The kind of thing in the list, as an [AppLink] names it.
  final String kind;

  /// The id of each thing, and its compact slip.
  final List<(String, Widget)> items;
  final String title;
  final double top;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(title, top: top),
        for (final (i, (id, slip)) in items.indexed)
          Glide(
            key: ValueKey(id),
            child: Padding(
              padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 12),
              child: Appear(
                index: i,
                child: Press(
                  onTap: () => context.openLink(AppLink(kind, id)),
                  give: .98,
                  child: SlipHero(id: '$kind-$id', child: slip),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
