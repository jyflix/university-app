import '../../../core/core.dart';
import 'pass_facts.dart';
import 'reason_sheet.dart';
import 'stamp_page.dart';

/// One outpass, whatever its state. While it needs the stamp it lies on the
/// desk; before and after that it says who has it.
class PassPage extends StatefulWidget {
  const PassPage(this.id, {super.key});
  final String id;

  @override
  State<PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<PassPage> {
  /// Whether the pass has waited for the stamp since the page was opened. The
  /// desk then stays after the stamp has come down.
  bool _desk = false;

  @override
  Widget build(BuildContext context) {
    final pass = context.watch<OutpassStore>().all.where((p) => p.id == widget.id).firstOrNull;
    if (pass == null) {
      return const GonePage(
        title: 'Outpass',
        line: 'This pass is not in the book any more.',
        action: 'See all slips',
        link: AppLink(LinkKind.outpass),
      );
    }
    if (pass.status == PassStatus.consented) _desk = true;
    if (pass.status == PassStatus.requested && pass.kind == PassKind.urgent) _desk = true;
    final stamped = pass.status == PassStatus.approved;
    return _desk &&
            !pass.overAt(context.watchNow()) &&
            (stamped || pass.status == PassStatus.consented || pass.status == PassStatus.requested)
        ? StampPage(pass)
        : _Follow(pass);
  }
}

/// A pass that the warden has nothing to stamp on: somebody else has it, or it
/// is over.
class _Follow extends StatelessWidget {
  const _Follow(this.pass);
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    final who = c.people.byId(pass.studentId);
    final now = context.watchNow();
    final late = pass.status == PassStatus.out && pass.lateAt(now), over = pass.overAt(now);
    final guardian = c.people.find(who.guardianId);
    return CampusPage(
      title: switch (pass.status) {
        _ when over => 'Not used',
        PassStatus.requested => '${who.first} is waiting',
        PassStatus.approved => '${who.first} may go',
        PassStatus.out => late ? '${who.first} is late' : '${who.first} is out',
        PassStatus.returned => '${who.first} is back',
        PassStatus.cancelled => 'Taken back',
        _ => 'Not this time',
      },
      footer: late || pass.status == PassStatus.requested && !over
          ? Row(
              children: [
                Expanded(
                  child: CampusButton(
                    'Write',
                    icon: Icons.chat_bubble_rounded,
                    tone: Tone.quiet,
                    onTap: () => context.writeTo(who),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CampusButton(
                    'Call ${who.first}',
                    icon: Icons.call_rounded,
                    onTap: () => context.call(who),
                  ),
                ),
              ],
            )
          : null,
      children: [
        SlipHero(id: '${LinkKind.outpass}-${pass.id}', child: OutpassSlip(pass)),
        const SizedBox(height: 24),
        if (pass.status != PassStatus.cancelled && !over) ...[
          Hands.outpass(context, pass),
          const SizedBox(height: 20),
        ],
        Text(_line(who, now, late), style: T.body.size(16.5).tint(context.hues.inkSoft)),
        if (pass.status == PassStatus.requested && guardian != null && !over) ...[
          const SizedBox(height: 16),
          Handoff(to: Role.guardian, doing: 'to sign it', link: AppLink(LinkKind.outpass, pass.id)),
        ],
        if (pass.status == PassStatus.approved && !over || pass.status == PassStatus.out) ...[
          const SizedBox(height: 16),
          Handoff(
            to: Role.security,
            doing: pass.status == PassStatus.out ? 'to punch it back in' : 'to open the gate',
            link: AppLink(LinkKind.outpass, pass.id),
          ),
        ],
        const SectionHead('About this trip'),
        PassFacts(pass),
        if (pass.status == PassStatus.requested && !over) ...[
          const SizedBox(height: 14),
          CampusButton('Not this time', tone: Tone.ghost, onTap: () => declinePass(context, pass)),
        ],
      ],
    );
  }

  String _line(Person who, DateTime now, bool late) => switch (pass.status) {
    _ when pass.overAt(now) =>
      'It ran until ${Fmt.dayTimeIn(pass.backBy, now)}, and ${who.first} did not go.',
    PassStatus.requested => 'A guardian signs first. Then it comes to your desk.',
    PassStatus.approved =>
      'Leaves ${Fmt.dayTimeIn(pass.leaveAt, now)}. The gate reads ${pass.code}.',
    PassStatus.out =>
      late
          ? '${Fmt.span(now.difference(pass.backBy))} past the time on the slip.'
          : 'Back ${Fmt.by(pass.backBy, now)}.',
    PassStatus.returned =>
      pass.lateAt(now)
          ? 'Came back ${Fmt.span(pass.inAt!.difference(pass.backBy))} late, ${Fmt.dayIn(pass.inAt!, now)}.'
          : 'Came back in time, ${Fmt.dayTimeIn(pass.inAt!, now)}.',
    PassStatus.declined =>
      '${pass.declinedBy == Role.guardian ? 'The guardian said no' : 'You said no'}. ${who.first} can write a new one.',
    _ => '${who.first} took this one back. Nobody has to do anything.',
  };
}
