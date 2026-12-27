import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/glide.dart';
import '../motion/press.dart';

/// Heading of a part of a page, with one optional action on the right.
class SectionHead extends StatelessWidget {
  const SectionHead(
    this.title, {
    super.key,
    this.action,
    this.onAction,
    this.trailing,
    this.top = Gap.section,
  });
  final String title;

  /// `See all`, `Add`, `Edit`.
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  /// Space above.
  final double top;

  @override
  Widget build(BuildContext context) => Glide(
    child: Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(title, style: T.heading.size(20))),
          ),
          if (action != null)
            Press(
              onTap: onAction,
              give: .92,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 0, 2),
                child: Text(action!, style: T.label.tint(context.hues.bloomText)),
              ),
            ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// One line in a list. It sits straight on the page, separated by a hairline,
/// not in a box of its own. With a key it moves to its new place when others
/// come and go, see [Glide].
class CampusRow extends StatelessWidget {
  const CampusRow({
    super.key,
    required this.title,
    this.sub,
    this.subLines = 2,
    this.leading,
    this.trailing,
    this.onTap,
    this.rule = true,
    this.faint = false,
    this.pad = 13,
  });
  final String title;
  final String? sub;
  final int subLines;

  /// Usually an avatar, a [GlyphDisc] or a figure, about 44 wide.
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Hairline below.
  final bool rule;

  /// Paler, for things that are over.
  final bool faint;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final body = DecoratedBox(
      decoration: BoxDecoration(
        border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: pad),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.tint(faint ? h.inkSoft : h.ink),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      sub!,
                      maxLines: subLines,
                      overflow: TextOverflow.ellipsis,
                      style: T.small.tint(h.inkSoft),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );
    return Glide(
      child: onTap == null
          ? MergeSemantics(child: body)
          : Press(onTap: onTap, give: .985, child: body),
    );
  }
}

/// An icon on a soft disc, for the start of a row.
class GlyphDisc extends StatelessWidget {
  const GlyphDisc(this.icon, {super.key, this.fill, this.ink, this.size = 44});
  final IconData icon;
  final Color? fill;
  final Color? ink;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: ShapeDecoration(
      color: fill ?? context.hues.bloomWash,
      shape: Corners.soft(size * .36),
    ),
    child: Icon(icon, size: size * .5, color: ink ?? context.hues.bloomText),
  );
}

/// A label with its value on the right, for summaries.
class Fact extends StatelessWidget {
  const Fact(
    this.label,
    this.value, {
    super.key,
    this.strong = false,
    this.valueColor,
    this.rule = false,
  });
  final String label;
  final String value;
  final bool strong;
  final Color? valueColor;

  /// Draws a line below, for a list of them.
  final bool rule;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: rule ? Border(bottom: BorderSide(color: context.hues.line)) : null,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: T.body.tint(context.hues.inkSoft))),
            const SizedBox(width: 16),
            // The value takes only the room it needs and leaves the rest to the
            // label.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * .6),
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: (strong ? T.lead.weight(720) : T.body.weight(580)).tint(
                  valueColor ?? context.hues.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A sheet of the page's paper colour for things that belong together, such as
/// a form or a summary. Use sparingly: most lists need no box.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: ShapeDecoration(color: context.hues.paper, shape: Corners.soft(22)),
    child: child,
  );
}
