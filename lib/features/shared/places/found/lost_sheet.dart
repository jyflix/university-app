import '../../../../core/core.dart';
import 'found_art.dart';

/// Asks what somebody lost. If one like it lies on the shelf, its page opens.
/// If not, the loss is noted, and they hear as soon as one is handed in.
/// Returns true only when it was noted.
Future<bool> loseSomething(BuildContext context) async {
  final campus = context.campus, me = context.me;
  final thing = await showCampusSheet<Thing>(
    context,
    title: 'What did you lose?',
    lead: 'Touch it, and you hear as soon as one is handed in.',
    builder: (sheet) => LayoutBuilder(
      builder: (context, box) {
        final across = MediaQuery.textScalerOf(context).scale(1) > 1.15 ? 3 : 4;
        return Wrap(
          runSpacing: 14,
          children: [
            for (final t in Thing.values)
              if (t != Thing.other)
                SizedBox(
                  width: box.maxWidth / across,
                  child: Press(
                    onTap: () => Navigator.pop(sheet, t),
                    label: t.label,
                    child: Column(
                      children: [
                        ThingPicture(t.label, tone: t.index % 6, size: 62),
                        const SizedBox(height: 5),
                        Text(
                          t.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.tiny.weight(620).tint(context.hues.ink),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    ),
  );
  if (thing == null || !context.mounted) return false;
  final there = campus.board.found
      .where(
        (f) =>
            !f.returned &&
            f.claimedBy == null &&
            f.byId != me.id &&
            !f.denied.contains(me.id) &&
            Thing.of(f.what) == thing,
      )
      .firstOrNull;
  if (there != null) {
    say(context, 'There is one on the shelf', icon: Icons.search_rounded, paper: Paper.lilac);
    context.openLink(AppLink(LinkKind.found, there.id));
    return false;
  }
  Buzz.thud(context);
  campus.board.miss(me.id, what: thing.label, words: thing.words);
  return true;
}

/// The things that the person signed in is missing, shown above the shelf.
class Missed extends StatelessWidget {
  const Missed({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    final board = context.watch<BoardStore>();
    final mine = [
      for (final n in board.lost)
        if (n.byId == me.id) n,
    ];
    return Resize(
      child: mine.isEmpty
          ? const SizedBox(width: double.infinity)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHead('You miss', top: 18),
                for (final (i, n) in mine.indexed)
                  CampusRow(
                    key: ValueKey(n.what),
                    leading: ThingPicture(n.what, tone: Thing.of(n.what).index % 6, size: 44),
                    title: n.what,
                    sub: 'You hear when one is handed in',
                    trailing: CampusButton(
                      'I have it',
                      small: true,
                      wide: false,
                      tone: Tone.quiet,
                      onTap: () {
                        Buzz.tap(context);
                        board.stopLooking(me.id, n.what);
                      },
                    ),
                    rule: i < mine.length - 1,
                  ),
              ],
            ),
    );
  }
}
