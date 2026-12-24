import '../../../core/core.dart';
import 'outpass_form.dart';

/// One pass and where it has got to. Every mark on it was made by somebody.
class OutpassPage extends StatefulWidget {
  const OutpassPage(this.id, {super.key});
  final String id;

  @override
  State<OutpassPage> createState() => _OutpassPageState();
}

class _OutpassPageState extends State<OutpassPage> {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<OutpassStore>();
    final pass = store.byId(widget.id);
    final now = context.watchNow();
    final link = AppLink(LinkKind.outpass, pass.id);
    return CampusPage(
      title: switch (pass.status) {
        PassStatus.requested => 'Waiting for a signature',
        PassStatus.consented => 'Waiting for the stamp',
        PassStatus.approved => 'Ready to go',
        PassStatus.out => pass.lateAt(now) ? 'You are late' : 'Out and about',
        PassStatus.returned => 'Back on campus',
        PassStatus.declined => 'Not this time',
        PassStatus.cancelled => 'Cancelled',
      },
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.outpass}-${pass.id}', child: OutpassSlip(pass)),
        const SizedBox(height: 18),
        Hands.outpass(context, pass),
        const SizedBox(height: 22),
        Swap(
          child: Column(key: ValueKey(pass.status), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...switch (pass.status) {
              PassStatus.requested => [Handoff(to: Role.guardian, doing: 'to sign it', link: link)],
              PassStatus.consented => [Handoff(to: Role.warden, doing: 'to stamp it', link: link)],
              PassStatus.approved => [_GateCode(pass), const SizedBox(height: 14), Handoff(to: Role.security, doing: 'to open the gate', link: link)],
              PassStatus.out => [_BackBy(pass, now), const SizedBox(height: 14), Handoff(to: Role.security, doing: 'to let you back in', link: link)],
              PassStatus.returned => [Text('In at ${Fmt.time(pass.inAt!)}${pass.lateAt(now) ? ', after the time on the slip.' : ', in good time.'}', style: T.body.size(16.5))],
              PassStatus.declined => [
                  Text('Change what was asked, and send a new one.', style: T.body.size(16.5)),
                  const SizedBox(height: 14),
                  CampusButton('Write a new one', icon: Icons.edit_rounded, onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => OutpassForm(like: pass)))),
                ],
              PassStatus.cancelled => [Text('You took this one back.', style: T.body.size(16.5))],
            },
            if (pass.active && pass.status != PassStatus.out) ...[
              const SizedBox(height: 10),
              CampusButton(
                'Take it back',
                tone: Tone.ghost,
                onTap: () async {
                  if (await confirm(context, title: 'Take this pass back?', line: 'The gate will no longer accept it.', yes: 'Take it back')) store.cancel(pass.id);
                },
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

/// The code the gate reads.
class _GateCode extends StatelessWidget {
  const _GateCode(this.pass);
  final Outpass pass;

  @override
  Widget build(BuildContext context) => Slip(
        paper: Paper.canary,
        child: Row(children: [
          CodeSquare(pass.code, size: 124),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Show this at the gate', style: T.heading.tint(Hues.slipInk)),
              const SizedBox(height: 5),
              Text('Or read out the number:', style: T.small.tint(Hues.slipInkSoft)),
              const SizedBox(height: 7),
              Text(pass.code, style: T.figure.size(27).tint(Hues.slipInk)),
            ]),
          ),
        ]),
      );
}

/// Time left before the gate counts you as late, as petals that fall.
class _BackBy extends StatelessWidget {
  const _BackBy(this.pass, this.now);
  final Outpass pass;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final left = pass.backBy.difference(now);
    final whole = pass.backBy.difference(pass.outAt ?? pass.leaveAt);
    final share = whole.inSeconds <= 0 ? 0.0 : (left.inSeconds / whole.inSeconds).clamp(0.0, 1.0);
    final late = left.isNegative;
    return Panel(
      child: Row(children: [
        Ring(share, color: late || share < .15 ? h.bad : h.bloom, child: Icon(late ? Icons.running_with_errors_rounded : Icons.directions_walk_rounded, color: late ? h.bad : h.bloomText)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(late ? 'Head back now' : '${Fmt.span(left)} left', style: T.heading.tint(late ? h.bad : h.ink)),
            const SizedBox(height: 2),
            Text(late ? 'You were due at ${Fmt.time(pass.backBy)}. The warden has been told.' : 'Be at the gate by ${Fmt.time(pass.backBy)}.', style: T.body.tint(h.inkSoft)),
          ]),
        ),
      ]),
    );
  }
}
