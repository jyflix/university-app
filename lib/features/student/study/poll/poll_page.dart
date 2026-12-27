import '../../../../core/core.dart';
import 'speech.dart';

/// A question from a teacher to the whole class. Once the student has answered,
/// or the poll is closed, the page shows how the class has voted.
class PollPage extends StatelessWidget {
  const PollPage(this.id, {super.key});

  /// The poll to show. Null, or an id that does not exist, shows the one that is
  /// open at the moment, or else the last one asked.
  final String? id;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final polls = context.watch<PollStore>();
    final me = context.me;
    final people = context.campus.people;
    final poll =
        polls.all.where((p) => p.id == id).firstOrNull ??
        polls.liveFor(me.section!) ??
        polls.forSection(me.section!).firstOrNull;
    if (poll == null) {
      return const CampusPage(
        title: 'Class poll',
        children: [
          EmptyState(
            title: 'No question yet',
            line: 'When a teacher asks the class something, you answer it here.',
          ),
        ],
      );
    }
    final mine = poll.votes[me.id];
    final show = mine != null || !poll.open;
    final size = people.section(poll.section).length;
    final asker = people.byId(poll.byId);
    return CampusPage(
      title: 'Class poll',
      children: [
        const SizedBox(height: 4),
        Speech(
          who: asker,
          line: '${asker.styled}, ${Fmt.ago(poll.at, context.watchNow())}',
          child: Text(poll.question, style: T.title.size(24)),
        ),
        const SizedBox(height: 22),
        for (final (i, option) in poll.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Option(
              index: i,
              text: option,
              votes: poll.countFor(i),
              share: poll.share(i),
              show: show,
              mine: mine == i,
              voters: [
                for (final e in poll.votes.entries)
                  if (e.value == i) people.byId(e.key),
              ],
              onTap: poll.open && mine != i
                  ? () {
                      Buzz.thud(context);
                      polls.vote(poll.id, me.id, i);
                    }
                  : null,
            ),
          ),
        const SizedBox(height: 8),
        Text('${poll.votes.length} of $size have answered', style: T.lead),
        const SizedBox(height: 2),
        Text(
          !poll.open
              ? 'The poll is closed.${poll.leader == null ? '' : ' Most said “${poll.options[poll.leader!]}”.'}'
              : mine == null
              ? 'Once you answer, you see what the others said.'
              : 'You can change your mind until it closes.',
          style: T.body.tint(h.inkSoft),
        ),
        if (poll.open)
          Text('This phone makes up the other answers.', style: T.body.tint(h.inkSoft)),
        if (poll.open && mine != null && poll.byId == Cast.teacher) ...[
          const SizedBox(height: 20),
          Handoff(
            to: Role.teacher,
            doing: 'to show the result',
            link: AppLink(LinkKind.poll, poll.id),
          ),
        ],
      ],
    );
  }
}

/// An answer: a key standing up from the page until the vote, then a bar that
/// fills with the class.
class _Option extends StatelessWidget {
  const _Option({
    required this.index,
    required this.text,
    required this.votes,
    required this.share,
    required this.show,
    required this.mine,
    required this.voters,
    required this.onTap,
  });
  final int index;
  final String text;
  final int votes;
  final double share;
  final bool show;
  final bool mine;
  final List<Person> voters;
  final VoidCallback? onTap;

  static const _depth = 6.0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final edge = Color.lerp(
      h.raised,
      h.dark ? Colors.black : const Color(0xFF3B2B6B),
      h.dark ? .5 : .2,
    )!;
    final fill = mine
        ? h.bloom.withValues(alpha: h.dark ? .5 : .32)
        : h.ink.withValues(alpha: h.dark ? .16 : .1);
    return Semantics(
      button: onTap != null,
      selected: mine,
      label: show
          ? '$text. ${Fmt.plural(votes, 'vote')}, ${Fmt.percent(share)}${mine ? '. Your answer' : ''}'
          : text,
      excludeSemantics: true,
      onTap: onTap,
      child: Press.builder(
        onTap: onTap,
        give: 1,
        builder: (context, pressed) => TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: show ? 1 : 0),
          duration: context.motion(const Duration(milliseconds: 260)),
          curve: Moves.ease,
          builder: (context, flat, child) {
            final down = _depth * (flat > pressed ? flat : pressed);
            return CustomPaint(
              painter: _KeyPainter(
                top: Color.lerp(h.raised, h.well, flat)!,
                edge: edge,
                down: down,
                depth: _depth,
              ),
              child: Padding(
                padding: EdgeInsets.only(top: down, bottom: _depth - down),
                child: child,
              ),
            );
          },
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: Corners.soft(16)),
            child: Stack(
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: show ? share : 0),
                    duration: context.motion(const Duration(milliseconds: 800)),
                    curve: Moves.calm,
                    builder: (_, v, _) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: v.clamp(0, 1),
                      child: ColoredBox(color: fill),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 62, minWidth: double.infinity),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                    child: Row(
                      children: [
                        _Tick(mine),
                        Expanded(
                          child: Text(text, style: T.lead.weight(mine ? 720 : 600).tint(h.ink)),
                        ),
                        if (show)
                          Appear(
                            index: index,
                            from: const Offset(16, 0),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 10),
                                if (voters.isNotEmpty)
                                  FaceStack(
                                    voters.reversed.take(3).toList(),
                                    size: 26,
                                    max: 3,
                                    edge: h.well,
                                  ),
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(minWidth: 26),
                                  child: Align(
                                    widthFactor: 1,
                                    alignment: Alignment.centerRight,
                                    child: RollingNumber(
                                      votes,
                                      style: T.figure.tint(h.ink),
                                      duration: const Duration(milliseconds: 420),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The check mark on the student's own answer. It comes in from the left and
/// moves the words over.
class _Tick extends StatelessWidget {
  const _Tick(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: on ? 1 : 0, end: on ? 1 : 0),
    duration: context.motion(Moves.brisk),
    curve: Moves.ease,
    builder: (_, v, child) => v == 0
        ? const SizedBox()
        : ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: Transform.scale(
                scale: .3 + .7 * v,
                child: Opacity(opacity: v.clamp(0, 1), child: child),
              ),
            ),
          ),
    child: Padding(
      padding: const EdgeInsets.only(right: 9),
      child: Icon(Icons.check_circle_rounded, size: 22, color: context.hues.bloomText),
    ),
  );
}

class _KeyPainter extends CustomPainter {
  _KeyPainter({required this.top, required this.edge, required this.down, required this.depth});
  final Color top;
  final Color edge;
  final double down;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) {
    Path slab(double from, double to) =>
        Corners.soft(16).getOuterPath(Rect.fromLTRB(0, from, size.width, to));
    if (down < depth) canvas.drawPath(slab(down, size.height), Paint()..color = edge);
    canvas.drawPath(slab(down, size.height - depth + down), Paint()..color = top);
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.down != down || old.top != top || old.edge != edge;
}
