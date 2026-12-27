import '../../../core/core.dart';
import '../kite/ward_day.dart';
import 'sign_page.dart';

/// The page of one outpass. The guardian signs it here while it waits for a
/// signature, and sees what became of it afterwards.
class PassPage extends StatelessWidget {
  const PassPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final passes = context.watch<OutpassStore>();
    if (!context.campus.has(AppLink(LinkKind.outpass, id))) {
      return const GonePage(
        title: 'Outpass',
        line: 'This pass is not in the book any more.',
        action: 'See all passes',
        link: AppLink(LinkKind.outpass),
      );
    }
    final pass = passes.byId(id);
    return PageSwap(
      ground: context.hues.ground,
      child: pass.status == PassStatus.requested && !pass.overAt(context.watchNow())
          ? SignPage(pass, key: const ValueKey('sign'))
          : _Follow(pass, key: const ValueKey('follow')),
    );
  }
}

class _Follow extends StatelessWidget {
  const _Follow(this.pass, {super.key});
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final name = context.ward.first;
    final warden = context.campus.people.persona(Role.warden);
    final link = AppLink(LinkKind.outpass, pass.id);
    final late = pass.lateAt(now), over = pass.overAt(now);
    return CampusPage(
      title: switch (pass.status) {
        _ when over => 'Not used',
        PassStatus.requested || PassStatus.consented => 'Signed',
        PassStatus.approved => 'Stamped and ready',
        PassStatus.out => late ? '$name is late' : '$name is out',
        PassStatus.returned => '$name is back',
        PassStatus.declined => 'Not this time',
        PassStatus.cancelled => 'Taken back',
      },
      children: [
        const SizedBox(height: 6),
        SlipHero(id: '${LinkKind.outpass}-${pass.id}', child: OutpassSlip(pass)),
        const SizedBox(height: 18),
        if (pass.status != PassStatus.cancelled && !over) ...[
          Hands.outpass(context, pass),
          const SizedBox(height: 22),
        ],
        Swap(
          child: Column(
            key: ValueKey((pass.status, over)),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (pass.status) {
              _ when over => [
                Text(
                  'It ran until ${Fmt.dayTimeIn(pass.backBy, now)}, and $name did not go.',
                  style: T.body.size(16.5),
                ),
              ],
              PassStatus.requested ||
              PassStatus.consented => [Handoff(to: Role.warden, doing: 'to stamp it', link: link)],
              PassStatus.approved => [
                Text(
                  '$name shows it at ${University.mainGate} ${Fmt.dayIn(pass.leaveAt, now)}. You hear from us when they leave.',
                  style: T.body.size(16.5),
                ),
                const SizedBox(height: 14),
                Handoff(to: Role.security, doing: 'to open the gate', link: link),
              ],
              PassStatus.out => [
                Text(
                  late
                      ? 'Due ${Fmt.at(pass.backBy, now)}, ${Fmt.span(now.difference(pass.backBy))} ago.'
                      : 'Back ${Fmt.by(pass.backBy, now)}. The gate tells you the moment they are.',
                  style: T.body.size(16.5).tint(late ? context.hues.bad : context.hues.ink),
                ),
                const SizedBox(height: 14),
                CampusButton(
                  late ? 'Write to ${warden.first}' : 'Write to $name',
                  tone: late ? Tone.bloom : Tone.quiet,
                  icon: Icons.chat_bubble_rounded,
                  onTap: () => context.writeTo(late ? warden : context.ward),
                ),
                const SizedBox(height: 14),
                Handoff(to: Role.security, doing: 'to let $name back in', link: link),
              ],
              PassStatus.returned => [
                Text(
                  'In ${Fmt.at(pass.inAt!, now)}, ${late ? '${Fmt.span(pass.inAt!.difference(pass.backBy))} late.' : 'in\u00A0good\u00A0time.'}',
                  style: T.body.size(16.5),
                ),
              ],
              PassStatus.declined => [
                Text(
                  pass.declinedBy == Role.guardian
                      ? 'You sent it back. $name can write a new one.'
                      : '${warden.first} said no. $name can write a new one.',
                  style: T.body.size(16.5),
                ),
                const SizedBox(height: 14),
                CampusButton(
                  'Write to $name',
                  tone: Tone.quiet,
                  icon: Icons.chat_bubble_rounded,
                  onTap: () => context.writeTo(context.ward),
                ),
              ],
              PassStatus.cancelled => [
                Text(
                  '$name took this one back. Nobody has to do anything.',
                  style: T.body.size(16.5),
                ),
              ],
            },
          ),
        ),
      ],
    );
  }
}

/// Every outpass the student asked for, the open ones first.
class PassList extends StatelessWidget {
  const PassList({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final name = context.ward.first;
    final all = context.watch<OutpassStore>().of(context.ward.id);
    final moving = context.campus.outpass.openOf(context.ward.id);
    final over = [
      for (final p in all)
        if (!moving.contains(p)) p,
    ]..sort((a, b) => b.leaveAt.compareTo(a.leaveAt));
    final home = over.where((p) => p.status == PassStatus.returned).length;
    void open(Outpass p) => context.openLink(AppLink(LinkKind.outpass, p.id));
    return CampusPage(
      title: 'Outpasses',
      lead:
          '$name writes one, you sign, ${context.campus.people.persona(Role.warden).first}\u00A0stamps.',
      children: [
        if (moving.isEmpty)
          EmptyState(
            title: 'Nothing to sign',
            line: 'A canary slip lands here the moment $name asks to go out.',
            compact: true,
          )
        else
          for (final (i, p) in moving.indexed)
            Padding(
              key: ValueKey(p.id),
              padding: EdgeInsets.only(top: i == 0 ? 6 : 14),
              child: Press(
                onTap: () => open(p),
                give: .98,
                child: SlipHero(
                  id: '${LinkKind.outpass}-${p.id}',
                  child: OutpassSlip(p, compact: true),
                ),
              ),
            ),
        if (over.isNotEmpty) ...[
          const SectionHead('Before'),
          if (home > 0)
            Text(
              '$name came back from ${Fmt.plural(home, 'trip')}${over.any((p) => p.lateAt(now)) ? '' : ', never late'}.',
              style: T.body.tint(context.hues.inkSoft),
            ),
          const SizedBox(height: 4),
          for (final p in over)
            CampusRow(
              key: ValueKey(p.id),
              leading: SizedBox(
                width: 46,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p.leaveAt.day}', style: T.figure.size(25)),
                    Text(Fmt.month(p.leaveAt), style: T.tiny.tint(context.hues.inkSoft)),
                  ],
                ),
              ),
              title: p.destination.split(',').first,
              sub: '${p.reason}. ${outpassLine(p, now)}',
              trailing: p.lateAt(now)
                  ? const Pill('Late', tone: PillTone.warn)
                  : p.status == PassStatus.declined
                  ? const Pill('Declined', tone: PillTone.bad)
                  : null,
              onTap: () => open(p),
              rule: p != over.last,
            ),
        ],
      ],
    );
  }
}
