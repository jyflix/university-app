import '../../../../core/core.dart';
import '../others/item_page.dart';
import 'box.dart';
import 'parcel_scene.dart';

/// My parcels at the gate. With [id], one of them with the code that gets it
/// out. The code is shown to nobody but its owner.
class ParcelPage extends StatelessWidget {
  const ParcelPage({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final mine = gate.parcelsFor(context.me.id);
    final one = id == null ? null : gate.parcels.where((p) => p.id == id).firstOrNull;
    if (id != null && one == null) return const DeadEnd(LinkKind.parcel);
    final waiting = [
      for (final p in mine)
        if (p.waiting) p,
    ];
    final ink = IndoorLight.of(context).ink;
    final (line, below) = switch (one) {
      null =>
        waiting.isEmpty
            ? ('Nothing to collect', 'You get a message when something arrives.')
            : (
                '${Fmt.plural(waiting.length, 'parcel')} for you',
                'Collect ${waiting.length == 1 ? 'it' : 'them'} at the gate, day or night.',
              ),
      Parcel(waiting: true) => (
        Packing.of(one) == Packing.letter ? 'A letter for you' : 'A parcel for you',
        'Came with ${one.carrier}, ${Fmt.dayTimeIn(one.at, now)}.',
      ),
      _ => ('It is yours now', 'Collected ${Fmt.dayTimeIn(one.collectedAt!, now)}.'),
    };
    return ScenePage(
      title: one == null ? 'Parcels' : one.carrier,
      edge: SceneEdge.flat,
      ink: ink,
      height: 420,
      picture: 200,
      headline: SceneTitle(line, above: University.mainGate, below: below, ink: ink),
      scene: (context, clear) => ParcelScene(
        clear: clear,
        parcels: one == null ? waiting : [one],
        onOpen: one == null ? (p) => context.openLink(AppLink(LinkKind.parcel, p.id)) : null,
      ),
      children: one == null ? _list(context, mine, waiting) : _tag(context, one, now),
    );
  }

  List<Widget> _list(BuildContext context, List<Parcel> mine, List<Parcel> waiting) {
    final done = [
      for (final p in mine)
        if (!p.waiting) p,
    ];
    if (mine.isEmpty) {
      return [
        const SizedBox(height: 22),
        Text(
          'Have parcels sent to ${University.mainGate}. ${context.campus.people.persona(Role.security).first} takes them in, and you get a code.',
          style: T.body.size(16.5).tint(context.hues.inkSoft),
        ),
      ];
    }
    return [
      SlipList(
        LinkKind.parcel,
        [for (final p in waiting) (p.id, ParcelSlip(p, showCode: true))],
        title: 'Waiting',
        top: 22,
      ),
      SlipList(
        LinkKind.parcel,
        [for (final p in done) (p.id, ParcelSlip(p, showCode: true, lift: .5))],
        title: 'Collected',
        top: waiting.isEmpty ? 22 : Gap.section,
      ),
    ];
  }

  List<Widget> _tag(BuildContext context, Parcel p, DateTime now) {
    final guard = context.campus.people.persona(Role.security);
    final letter = Packing.of(p) == Packing.letter;
    return [
      const SizedBox(height: 22),
      SlipHero(id: '${LinkKind.parcel}-${p.id}', child: ParcelTag(p)),
      const SizedBox(height: 26),
      Trail([
        TrailStep(
          '${p.carrier} brought it',
          sub: Fmt.dayTime(p.at, now),
          done: true,
          icon: Icons.local_shipping_rounded,
        ),
        TrailStep(
          'You read out the code',
          sub: 'At ${University.mainGate}',
          done: !p.waiting,
          who: context.me,
        ),
        TrailStep(
          p.waiting ? '${guard.first} hands it over' : '${guard.first} handed it over',
          sub: p.waiting ? 'The tag gets a stamp' : Fmt.dayTime(p.collectedAt!, now),
          done: !p.waiting,
          who: guard,
        ),
      ]),
      if (p.waiting) ...[
        const SizedBox(height: 24),
        Handoff(
          to: Role.security,
          doing: 'to hand over the ${letter ? 'letter' : 'parcel'}',
          link: AppLink(LinkKind.parcel, p.id),
        ),
        const SizedBox(height: 18),
        CampusButton(
          'Show the way to the gate',
          icon: Icons.map_rounded,
          tone: Tone.quiet,
          onTap: () => context.openLink(const AppLink(LinkKind.map, 'gate')),
        ),
      ],
    ];
  }
}

/// The tag that hangs on the box, with four digits large enough to hold up at
/// the counter.
class ParcelTag extends StatelessWidget {
  const ParcelTag(this.parcel, {super.key});
  final Parcel parcel;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final p = parcel;
    return Stamped(
      key: ValueKey('${p.id}-${p.waiting}'),
      down: !p.waiting,
      at: const Alignment(0, -.1),
      stamp: RubberStamp(
        'COLLECTED',
        sub: p.collectedAt == null ? null : Fmt.dayTime(p.collectedAt!, now).toUpperCase(),
        size: 30,
      ),
      child: Slip(
        paper: Paper.lilac,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SlipHead(title: 'Parcel tag', issuer: University.mainGate, number: p.code),
            const SizedBox(height: 18),
            Semantics(
              label: 'Code ${p.otp.split('').join(' ')}',
              child: ExcludeSemantics(
                child: FittedBox(
                  child: Row(
                    children: [
                      for (final d in p.otp.split(''))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0x73FFFFFF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SizedBox(
                              width: 62,
                              height: 84,
                              child: Center(
                                child: Text(
                                  d,
                                  textScaler: TextScaler.noScaling,
                                  style: T.figureLarge
                                      .size(66)
                                      .copyWith(height: 1)
                                      .tint(
                                        p.waiting
                                            ? Hues.slipInk
                                            : Hues.slipInkSoft.withValues(alpha: .5),
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              p.waiting
                  ? 'Read this out at the counter. Only you can see it.'
                  : 'The code is used up.',
              textAlign: TextAlign.center,
              style: T.small.weight(540).tint(Hues.slipInkSoft),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: SlipField('Brought by', p.carrier)),
                const SizedBox(width: 18),
                Expanded(child: SlipField('What', p.note.isEmpty ? 'Parcel' : p.note)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
