import '../../../core/core.dart';
import '../parcels/shelf.dart';
import '../parcels/shelf_page.dart';
import 'ask_host_form.dart';
import 'hook_board.dart';

/// The Visitors tab, the inside of the booth: guests, parcels, and lost things
/// to hand back.
class VisitorsPage extends StatelessWidget {
  const VisitorsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final coming = gate.visitorsWith(VisitorStatus.expected)
      ..sort((a, b) => a.expectedAt.compareTo(b.expectedAt));
    final due = [
      for (final v in coming)
        if (v.welcome != false) v,
    ];
    final next = due.firstOrNull;
    final light = IndoorLight.of(context);
    final headline = SceneTitle(
      switch (due.length) {
        0 => 'Nobody is due',
        1 => 'One guest to come',
        final n => '$n guests to come',
      },
      above: 'Visitors',
      below: next == null
          ? 'New passes hang themselves up here'
          : 'Pull a pass off its hook to let them in',
      ink: light.ink,
      size: 32,
    );
    return SceneHome(
      title: 'Visitors',
      height: 440,
      ink: light.ink,
      edge: SceneEdge.flat,
      headline: headline,
      scene: HookBoard(
        clear: SceneTitle.clearOf(context, headline),
        guests: due,
        onTake: (v) => _take(context, v),
      ),
      children: [
        const SizedBox(height: 18),
        CampusButton(
          'Someone not on the list',
          icon: Icons.person_add_alt_1_rounded,
          tone: Tone.quiet,
          onTap: () => context.push(const AskHostForm()),
        ),
        _People('To turn away', [
          for (final v in coming)
            if (v.welcome == false) v,
        ], sub: (v) => '${context.campus.people.byId(v.hostId).first} does not expect them'),
        _People(
          'Inside now',
          gate.visitorsWith(VisitorStatus.inside),
          empty: 'No guests on campus.',
          sub: (v) => 'Since ${Fmt.time(v.inAt ?? now)}, ${Fmt.inside(v.purpose)}',
        ),
        SectionHead(
          'Parcels',
          action: 'The shelf',
          onAction: () => context.push(const ShelfPage()),
        ),
        ParcelShelf(gate.waitingParcels),
        const _Claimed(),
        _People(
          'Gone',
          [
            for (final v in gate.visitors)
              if ((v.status == VisitorStatus.left || v.status == VisitorStatus.turnedAway) &&
                  now.difference(v.outAt ?? v.expectedAt).inHours < 30)
                v,
          ],
          sub: (v) =>
              '${v.status == VisitorStatus.left ? 'Left' : 'Turned away'} at ${Fmt.time(v.outAt ?? now)}',
        ),
      ],
    );
  }

  static void _take(BuildContext context, Visitor v) {
    final host = context.campus.people.find(v.hostId);
    context.campus.gate.checkIn(v.id);
    say(
      context,
      '${v.short} is in. ${host?.first ?? 'The office'} knows.',
      icon: Icons.door_front_door_rounded,
      paper: Paper.lilac,
    );
  }

  static void _seeOut(BuildContext context, Visitor v) {
    Buzz.tap(context);
    context.campus.gate.checkOut(v.id);
    say(
      context,
      '${v.short} has left. The time is in the book.',
      icon: Icons.logout_rounded,
      paper: Paper.lilac,
    );
  }
}

class _People extends StatelessWidget {
  const _People(this.title, this.guests, {required this.sub, this.empty});
  final String title;
  final List<Visitor> guests;
  final String Function(Visitor) sub;
  final String? empty;

  @override
  Widget build(BuildContext context) => GlideColumn(
    children: [
      if (guests.isNotEmpty || empty != null) SectionHead(title),
      if (guests.isEmpty && empty != null) Text(empty!, style: T.body.tint(context.hues.inkSoft)),
      for (final (i, v) in guests.indexed) _row(context, v, rule: i < guests.length - 1),
    ],
  );

  Widget _row(BuildContext context, Visitor v, {required bool rule}) => CampusRow(
    key: ValueKey(v.id),
    leading: FaceAvatar(v.face, size: 44, seed: stableHash(v.id)),
    title: v.name,
    sub: sub(v),
    faint: v.status == VisitorStatus.left || v.status == VisitorStatus.turnedAway,
    trailing: v.status == VisitorStatus.inside
        ? CampusButton(
            'See out',
            tone: Tone.quiet,
            small: true,
            wide: false,
            onTap: () => VisitorsPage._seeOut(context, v),
          )
        : null,
    onTap: () => context.openLink(AppLink(LinkKind.visitor, v.id)),
    rule: rule,
  );
}

/// Lost things that somebody has asked for.
class _Claimed extends StatelessWidget {
  const _Claimed();

  @override
  Widget build(BuildContext context) {
    final things = [
      for (final f in context.watch<BoardStore>().found)
        if (f.claimedBy != null && !f.returned) f,
    ];
    if (things.isEmpty) return const SizedBox.shrink();
    final people = context.campus.people;
    return GlideColumn(
      children: [
        SectionHead(
          'To hand back',
          action: 'All lost things',
          onAction: () => context.openLink(const AppLink(LinkKind.found)),
        ),
        for (final (i, f) in things.indexed)
          CampusRow(
            key: ValueKey(f.id),
            leading: FaceAvatar.of(people.byId(f.claimedBy!)),
            title: f.what,
            sub: '${people.byId(f.claimedBy!).name} says it is theirs',
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => context.openLink(AppLink(LinkKind.found, f.id)),
            rule: i < things.length - 1,
          ),
      ],
    );
  }
}
