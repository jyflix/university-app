import 'dart:math' as math;

import '../../../core/core.dart';
import 'roll_call.dart';

/// The button for the next step of the round, on the lawn below the house:
/// count everyone who is in, mark the others as missing, close the round,
/// leave.
class RoundFooter extends StatelessWidget {
  const RoundFooter(this.roll, {super.key, required this.asleep, required this.onClose});
  final RollCall roll;
  final bool asleep;
  final VoidCallback onClose;

  /// The height a single button needs.
  static const plain = 54.0;

  void _everyone(BuildContext context) {
    Buzz.thud(context);
    context.campus.hostel.tickEveryoneIn();
  }

  void _rest(BuildContext context) {
    Buzz.tap(context);
    final hostel = context.campus.hostel;
    for (final p in hostel.residents) {
      if (hostel.presenceOf(p.id) != Presence.out && hostel.rollOf(p.id) == null) {
        hostel.tick(p.id, present: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hostel = context.campus.hostel;
    final waiting = [
      for (final p in hostel.residents)
        if (hostel.presenceOf(p.id) != Presence.out && hostel.rollOf(p.id) == null) p,
    ];
    final somebody = waiting.any((p) => hostel.presenceOf(p.id) == Presence.room);
    final step = asleep ? 'asleep' : (roll.done ? 'done' : (somebody ? 'count' : 'rest'));
    return Swap(
      alignment: Alignment.bottomCenter,
      child: Column(
        key: ValueKey(step),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (step) {
          'count' => [
            CampusButton(
              'Everyone who is in',
              icon: Icons.done_all_rounded,
              tone: Tone.quiet,
              onTap: () => _everyone(context),
            ),
          ],
          'rest' => [
            Center(child: _NoAnswer(waiting)),
            const SizedBox(height: 10),
            CampusButton(
              switch (waiting.length) {
                1 => 'Mark ${waiting.first.first} as not in',
                2 => 'Mark both as not in',
                final n => 'Mark all $n as not in',
              },
              tone: Tone.quiet,
              onTap: () => _rest(context),
            ),
          ],
          'done' => [
            if (roll.missing.isNotEmpty) ...[MissingSlip(roll.missing), const SizedBox(height: 12)],
            CampusButton('Good night', icon: Icons.nightlight_round, onTap: onClose),
          ],
          _ => [
            if (roll.missing.isNotEmpty) ...[
              Handoff(
                to: Role.security,
                doing:
                    'to look out for ${roll.missing.length == 1 ? roll.missing.first.first : 'them'}',
                link: const AppLink(LinkKind.outpass),
              ),
              const SizedBox(height: 12),
            ],
            CampusButton('Done', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop()),
          ],
        },
      ),
    );
  }
}

/// The people who have not been counted and are not in their rooms. They stand
/// on a plate, because the flowers on the lawn would make the text hard to
/// read.
class _NoAnswer extends StatelessWidget {
  const _NoAnswer(this.people);
  final List<Person> people;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(color: context.hues.paper, shape: Corners.soft(18)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 8, 16, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The faces overlap a little.
          for (final (i, p) in people.take(3).indexed)
            Align(
              widthFactor: i == math.min(3, people.length) - 1 ? 1 : .68,
              alignment: Alignment.centerLeft,
              child: FaceAvatar.of(p, size: 34),
            ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              '${namesOf(people)} did not answer',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: T.body.weight(560).copyWith(height: 1.2).tint(context.hues.ink),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Who did not answer, with a way to reach each of them before the lights go
/// out.
class MissingSlip extends StatelessWidget {
  const MissingSlip(this.missing, {super.key});
  final List<Person> missing;

  @override
  Widget build(BuildContext context) {
    final guard = context.campus.people.persona(Role.security);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .32),
      child: Slip(
        paper: Paper.white,
        padding: const EdgeInsets.fromLTRB(16, 13, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Not in tonight', style: T.heading.tint(Hues.slipInk)),
            Text(
              '${guard.first} gets ${missing.length == 1 ? 'this name' : 'these names'} when you say good night.',
              style: T.small.tint(Hues.slipInkSoft),
            ),
            const SizedBox(height: 4),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final p in missing)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          FaceAvatar.of(p, size: 40),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${p.first}, ${p.room}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.lead.tint(Hues.slipInk),
                                ),
                                Text(
                                  whereIs(context.campus, p),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.small.tint(Hues.slipInkSoft),
                                ),
                              ],
                            ),
                          ),
                          RoundButton(
                            Icons.call_rounded,
                            label: 'Call ${p.first}',
                            onTap: () => context.call(p),
                            fill: const Color(0x14241C30),
                            ink: Hues.slipInk,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
