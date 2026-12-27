import 'dart:math' as math;

import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall_palette.dart';
import 'answered.dart';
import 'ask_page.dart';
import 'poll_bars.dart';

/// One question, large enough to hold the phone up to the room. Bars grow
/// while people answer.
class PollPage extends StatefulWidget {
  const PollPage(this.id, {super.key});
  final String id;

  @override
  State<PollPage> createState() => _PollPageState();
}

class _PollPageState extends State<PollPage> {
  /// Whether the bars are hidden, so that nobody just votes with the crowd.
  bool _covered = false;

  void _stop() {
    Buzz.thud(context);
    context.campus.polls.close(widget.id);
    setState(() => _covered = false);
  }

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    final polls = context.watch<PollStore>();
    if (!context.campus.has(AppLink(LinkKind.poll, widget.id))) {
      return const GonePage(
        title: 'Question',
        line: 'The board was wiped.',
        action: 'See all questions',
        link: AppLink(LinkKind.poll),
      );
    }
    final poll = polls.byId(widget.id);
    final people = context.campus.people.section(poll.section);
    final media = MediaQuery.of(context);
    final now = context.watchNow();
    final best = poll.open ? null : poll.leader;
    final ira =
        poll.open &&
        poll.section == context.campus.people.persona(Role.student).section &&
        !poll.votes.containsKey(Cast.student);
    final chip = HallPalette.chalk.withValues(alpha: .16);
    final small = media.size.height < 720;
    return Scaffold(
      backgroundColor: look.frameLight,
      body: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(9, 0, 9, 0),
              decoration: BoxDecoration(
                color: look.board,
                border: Border.symmetric(vertical: BorderSide(color: look.frame, width: 3)),
              ),
              child: ChalkGrain(
                board: look.board,
                child: Padding(
                  padding: EdgeInsets.only(top: media.padding.top + 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const SizedBox(width: 16),
                          RoundButton(
                            Icons.arrow_back_rounded,
                            label: 'Back',
                            onTap: () => Navigator.maybePop(context),
                            fill: chip,
                            ink: HallPalette.chalk,
                          ),
                          const Spacer(),
                          if (poll.open)
                            Press(
                              onTap: () => setState(() => _covered = !_covered),
                              selected: _covered,
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: chip,
                                  shape: const StadiumBorder(),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 11, 16, 12),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _covered
                                            ? Icons.visibility_rounded
                                            : Icons.visibility_off_rounded,
                                        size: 20,
                                        color: HallPalette.chalk,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _covered ? 'Show the bars' : 'Cover the bars',
                                        style: T.label.tint(HallPalette.chalk),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 16),
                        ],
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          // The chalk ring round the winner may reach into the margin.
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: ChalkText(
                                    poll.question,
                                    size: small || poll.question.length > 60 ? 27 : 33,
                                    weight: 700,
                                    width: 102,
                                    lines: 5,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                ChalkText(whoAnswers(context, poll), size: 15, lines: 2),
                                const SizedBox(height: 14),
                                for (var i = 0; i < poll.options.length; i++)
                                  _Option(poll, i, covered: _covered, best: best),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ChalkText(
                                        '${poll.votes.length} of ${people.length} answered',
                                        size: 18,
                                        weight: 640,
                                        shrink: true,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    ChalkText('Asked ${Fmt.ago(poll.at, now)}', size: 15),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                WhoAnswered(
                                  people,
                                  done: poll.votes.keys.toSet(),
                                  pitch: small || poll.options.length > 3 ? 27 : 36,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // The ledge, where the chalk lies.
          ColoredBox(
            color: context.hues.ground,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 11,
                  decoration: BoxDecoration(
                    color: look.frameLight,
                    border: Border(top: BorderSide(color: look.benchTop, width: 3)),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    Gap.page,
                    12,
                    Gap.page,
                    math.max(14, media.padding.bottom),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Resize(
                        child: ira
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Handoff(
                                  to: Role.student,
                                  doing: 'to answer',
                                  link: AppLink(LinkKind.poll, poll.id),
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      poll.open
                          ? CampusButton(
                              'Stop and show the result',
                              icon: Icons.front_hand_rounded,
                              onTap: _stop,
                            )
                          : CampusButton(
                              'Ask something else',
                              icon: Icons.edit_rounded,
                              onTap: () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                  builder: (_) => AskPage(section: poll.section),
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.poll, this.i, {required this.covered, required this.best});
  final Poll poll;
  final int i;
  final bool covered;

  /// The answer most people gave, once the question is closed.
  final int? best;

  @override
  Widget build(BuildContext context) {
    final won = best == i;
    final n = poll.countFor(i);
    return Semantics(
      label: covered
          ? poll.options[i]
          : '${poll.options[i]}: $n, ${Fmt.percent(poll.share(i))}${won ? ', most answers' : ''}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(
              end: won
                  ? HallPalette.yellowChalk
                  : HallPalette.chalk.withValues(alpha: best == null ? 1 : .72),
            ),
            duration: context.motion(Moves.settle),
            builder: (context, color, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: ChalkText(
                        poll.options[i],
                        size: 21,
                        weight: 620,
                        lines: 2,
                        color: color!,
                      ),
                    ),
                    const SizedBox(width: 18),
                    if (!covered)
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: won ? 1 : 0),
                          duration: context.motion(const Duration(milliseconds: 1100)),
                          curve: const Interval(.4, 1, curve: Moves.inOut),
                          builder: (_, t, child) => CustomPaint(
                            foregroundPainter: ChalkRing(t, HallPalette.yellowChalk),
                            child: child,
                          ),
                          child: RollingNumber(n, style: T.figure.size(29).tint(color)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                ChalkBar(covered ? 0 : poll.share(i), height: 30, seed: i + 1, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
