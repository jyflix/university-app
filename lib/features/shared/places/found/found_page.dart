import 'dart:math' as math;

import '../../../../core/core.dart';
import '../map/campus_life.dart';
import 'found_art.dart';
import 'shelf_page.dart';

/// One thing from the shelf, close up. Its owner can ask for it here.
class FoundPage extends StatelessWidget {
  const FoundPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final board = context.watch<BoardStore>();
    final item = board.found.where((f) => f.id == id).firstOrNull;
    if (item == null) return const GonePage(title: 'Lost and found', line: 'This is no longer on the shelf.', action: 'See the shelf', link: AppLink(LinkKind.found));
    final h = context.hues;
    final now = context.watchNow();
    final me = context.me;
    final people = context.campus.people;
    final finder = people.byId(item.byId);
    final owner = people.find(item.claimedBy);
    final mine = item.claimedBy == me.id;
    final place = placeOf(item.place);
    return CampusPage(
      title: item.what,
      footer: switch (item) {
        FoundItem(returned: true) => null,
        FoundItem(claimedBy: null) => CampusButton('This is mine', icon: Icons.pan_tool_alt_rounded, onTap: () {
            Buzz.thud(context);
            board.claim(id, me.id);
          }),
        _ when me.role == Role.security => Column(mainAxisSize: MainAxisSize.min, children: [
            CampusButton('Hand it to ${owner!.first}', icon: Icons.handshake_rounded, onTap: () => board.handBack(id)),
            const SizedBox(height: 6),
            CampusButton('Not ${owner.first}’s, back on the shelf', tone: Tone.ghost, onTap: () {
              Buzz.tap(context);
              board.reject(id);
              say(context, '${owner.first} knows it is not theirs', icon: Icons.undo_rounded, paper: Paper.canary);
            }),
          ]),
        _ => null,
      },
      slivers: [
        SliverToBoxAdapter(child: _CloseUp(item: item, owner: owner)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 20, Gap.page, 0),
          sliver: SliverList.list(children: [
            if (item.note.isNotEmpty) ...[Text(item.note, style: T.body.size(18)), const SizedBox(height: 10)],
            CampusRow(
              leading: SizedBox(width: 34, child: Icon(Icons.place_rounded, size: 25, color: h.bloomText)),
              title: item.place,
              sub: 'Found ${Fmt.ago(item.at, now)}',
              trailing: place == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
              onTap: place == null ? null : () => context.openLink(AppLink(LinkKind.map, place)),
            ),
            CampusRow(
              leading: FaceAvatar.of(finder, size: 40),
              title: finder.id == me.id ? 'You handed it in' : '${finder.styled} handed it in',
              sub: finder.title,
              rule: false,
            ),
            const SizedBox(height: 14),
            if (item.returned)
              Text(mine ? 'It is back with you.' : 'It is back with its owner.', style: T.lead)
            else if (mine) ...[
              Text('Say at the gate what makes it yours. Security checks, then hands it over.', style: T.body.tint(h.inkSoft)),
              const SizedBox(height: 16),
              Handoff(to: Role.security, doing: 'to hand it back', link: AppLink(LinkKind.found, id)),
            ] else if (owner != null)
              Text(me.role == Role.security ? '${owner.name} says it is theirs. Ask what makes it theirs before you hand it over.' : 'Somebody has asked for it. If they are wrong, it comes back to the shelf.',
                  style: T.body.tint(h.inkSoft)),
          ]),
        ),
      ],
    );
  }
}

/// The object under a lamp, with its tag turned round once somebody asks.
class _CloseUp extends StatelessWidget {
  const _CloseUp({required this.item, required this.owner});
  final FoundItem item;
  final Person? owner;

  @override
  Widget build(BuildContext context) {
    final night = context.hues.dark;
    final mine = owner?.id == context.me.id;
    return SizedBox(
      height: 318,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: ShelfPainter(night: night, board: 252, top: true))),
        Positioned.fill(child: CustomPaint(painter: _LampPainter(night: night))),
        Positioned(
          left: 34,
          bottom: 318 - 252,
          child: AnimatedSlide(
            offset: item.returned ? const Offset(-1.4, 0) : Offset.zero,
            duration: context.motion(const Duration(milliseconds: 700)),
            curve: Curves.easeInCubic,
            child: Hero(tag: 'found-${item.id}', child: ThingPicture(item, size: 184)),
          ),
        ),
        Positioned(
          right: 26,
          top: 98,
          width: 136,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: owner == null ? 0 : 1),
            duration: context.motion(const Duration(milliseconds: 780)),
            curve: Moves.spring,
            builder: (context, t, _) {
              final back = t > .5;
              return Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .002)
                  ..rotateY(math.pi * (back ? t - 1 : t)),
                child: LuggageTag(
                  string: 26,
                  paper: back ? Paper.canary : Paper.buff,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(back ? (item.returned ? 'Went home with' : 'Asked for by') : 'Lost property', style: T.tiny.tint(Hues.slipInkSoft)),
                    const SizedBox(height: 3),
                    // Other people's names are not everybody's business.
                    Text(back ? (mine || context.me.role == Role.security ? owner!.name : 'Somebody') : Fmt.date(item.at), style: T.lead),
                    if (!back) Text(Fmt.time(item.at), style: T.small),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// A warm cone of light on the object.
class _LampPainter extends CustomPainter {
  _LampPainter({required this.night});
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    const c = Offset(126, 150);
    canvas.drawCircle(
        c,
        170,
        Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD98A).withValues(alpha: night ? .5 : .42), const Color(0x00FFD98A)]).createShader(Rect.fromCircle(center: c, radius: 170)));
  }

  @override
  bool shouldRepaint(_LampPainter old) => old.night != night;
}
