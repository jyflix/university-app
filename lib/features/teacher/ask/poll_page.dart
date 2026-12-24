import 'dart:math' as math;

import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall_palette.dart';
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
  /// Keeps the bars covered, so nobody votes with the crowd.
  bool _covered = false;

  void _stop() {
    Buzz.thud(context);
    context.campus.polls.close(widget.id);
    setState(() => _covered = false);
  }

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    final poll = context.watch<PollStore>().byId(widget.id);
    final people = context.campus.people.section(poll.section);
    final media = MediaQuery.of(context);
    final now = context.watchNow();
    final best = poll.open ? null : leader(poll);
    final ira = poll.open && poll.section == context.campus.people.persona(Role.student).section && !poll.votes.containsKey(Cast.student);
    final chip = HallPalette.chalk.withValues(alpha: .16);
    return Scaffold(
      backgroundColor: look.frameLight,
      body: Column(children: [
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(9, 0, 9, 0),
            decoration: BoxDecoration(color: look.board, border: Border.symmetric(vertical: BorderSide(color: look.frame, width: 3))),
            child: ChalkGrain(
              board: look.board,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, media.padding.top + 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.maybePop(context), fill: chip, ink: HallPalette.chalk),
                    const Spacer(),
                    if (poll.open)
                      Press(
                        onTap: () => setState(() => _covered = !_covered),
                        selected: _covered,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(color: chip, shape: const StadiumBorder()),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 11, 16, 12),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(_covered ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20, color: HallPalette.chalk),
                              const SizedBox(width: 8),
                              Text(_covered ? 'Show the bars' : 'Cover the bars', style: T.label.tint(HallPalette.chalk)),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 16, bottom: 20),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Semantics(header: true, child: ChalkText(poll.question, size: 33, weight: 700, width: 102, lines: 5)),
                          const SizedBox(height: 22),
                          for (var i = 0; i < poll.options.length; i++) _Option(poll, i, covered: _covered, best: best == i),
                          const SizedBox(height: 6),
                          _Count(poll, people, now),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
        // The ledge, where the chalk lies.
        ColoredBox(
          color: context.hues.ground,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(height: 11, decoration: BoxDecoration(color: look.frameLight, border: Border(top: BorderSide(color: look.benchTop, width: 3)))),
            Padding(
              padding: EdgeInsets.fromLTRB(Gap.page, 12, Gap.page, math.max(14, media.padding.bottom)),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (ira) ...[Handoff(to: Role.student, doing: 'to answer', link: AppLink(LinkKind.poll, poll.id)), const SizedBox(height: 10)],
                poll.open
                    ? CampusButton('Stop and show the result', icon: Icons.front_hand_rounded, onTap: _stop)
                    : CampusButton('Ask something else', icon: Icons.edit_rounded, onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AskPage(section: poll.section)))),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option(this.poll, this.i, {required this.covered, required this.best});
  final Poll poll;
  final int i;
  final bool covered;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final color = best ? HallPalette.yellowChalk : HallPalette.chalk;
    final n = poll.countFor(i);
    return Semantics(
      label: covered ? poll.options[i] : '${poll.options[i]}: $n, ${Fmt.percent(poll.share(i))}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: ChalkText(poll.options[i], size: 22, weight: best ? 720 : 600, lines: 2, color: color)),
              const SizedBox(width: 12),
              if (!covered) RollingNumber(n, style: T.figure.size(30).tint(color)),
            ]),
            const SizedBox(height: 6),
            ChalkBar(covered ? 0 : poll.share(i), height: 40, seed: i + 1, color: color),
          ]),
        ),
      ),
    );
  }
}

/// How many answered, and the faces of the last ones who did.
class _Count extends StatelessWidget {
  const _Count(this.poll, this.people, this.now);
  final Poll poll;
  final List<Person> people;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final latest = [for (final id in poll.votes.keys.toList().reversed.take(5)) context.campus.people.byId(id)];
    return Row(children: [
      if (latest.isNotEmpty) ...[FaceStack(latest, size: 34, max: 5, edge: HallPalette.of(context).board), const SizedBox(width: 12)],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ChalkText('${poll.votes.length} of ${people.length} answered', size: 18, weight: 640),
          ChalkText('${poll.section}, asked ${Fmt.ago(poll.at, now)}', size: 15),
        ]),
      ),
    ]);
  }
}
