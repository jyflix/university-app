import 'dart:async';
import 'dart:math' as math;

import '../../../../core/core.dart';
import 'found_art.dart';
import 'found_form.dart';
import 'lost_sheet.dart';
import 'luggage_tag.dart';
import 'spider.dart';

/// Lost and found: the wooden shelf behind the counter at Banyan Gate, with
/// every object on it and a luggage tag on each.
class ShelfPage extends StatefulWidget {
  const ShelfPage({super.key});

  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

class _ShelfPageState extends State<ShelfPage> {
  final _scroll = ScrollController();

  /// The id of what was handed in a moment ago.
  String? _fresh;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Asks what was lost and scrolls to the top, where missing things are shown.
  Future<void> _lose() async {
    if (!await loseSomething(context) || !mounted || _scroll.offset <= 0) return;
    context.calm
        ? _scroll.jumpTo(0)
        : unawaited(_scroll.animateTo(0, duration: Moves.settle, curve: Moves.ease));
  }

  Future<void> _report() async {
    final id = await context.push<String>(const FoundForm());
    if (id == null || !mounted) return;
    setState(() => _fresh = id);
    say(context, 'It is on the shelf', icon: Icons.volunteer_activism_rounded, paper: Paper.lilac);
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final f in context.watch<BoardStore>().found)
        if (!f.returned) f,
    ];
    final gone = context.campus.board.found.length - items.length;
    final media = MediaQuery.of(context);
    final across = media.size.width / media.textScaler.scale(1) > 270 ? 2 : 1;
    final rows = math.max(across == 1 ? 1 : 3, (items.length / across).ceil());
    return CampusPage(
      controller: _scroll,
      title: 'Lost and found',
      lead: items.isEmpty
          ? 'Nothing is waiting for its owner.'
          : 'Kept at ${University.mainGate} until someone asks for it.',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CampusButton('I found something', icon: Icons.volunteer_activism_rounded, onTap: _report),
          const SizedBox(height: 6),
          CampusButton('I lost something', tone: Tone.ghost, onTap: () => unawaited(_lose())),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: Gap.page),
                child: Missed(),
              ),
              const SizedBox(height: 8),
              for (var r = 0; r < rows; r++)
                _Shelf(
                  first: r == 0,
                  children: [
                    if (items.isEmpty && r == 0) const Expanded(child: _Lodger()),
                    for (var i = r * across; i < (r + 1) * across; i++)
                      if (items.isNotEmpty || i > 0)
                        Expanded(
                          child: i < items.length
                              ? _Kept(items[i], fresh: items[i].id == _fresh, index: i)
                              : const SizedBox(),
                        ),
                  ],
                ),
              if (gone > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.page, 20, Gap.page, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${Fmt.plural(gone, 'thing')} went home already.',
                      style: T.body.tint(context.hues.inkSoft),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One board of the shelf with what stands on it.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.first, required this.children});
  final bool first;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: ShelfPainter(night: context.hues.dark, board: 138, top: first),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(26, 28, 26, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 188),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    ),
  );
}

class _Kept extends StatelessWidget {
  const _Kept(this.item, {required this.fresh, required this.index});
  final FoundItem item;
  final bool fresh;
  final int index;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final claimed = item.claimedBy != null;
    return Press(
      onTap: () => context.openLink(AppLink(LinkKind.found, item.id)),
      give: .94,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          children: [
            Appear(
              index: fresh ? 0 : math.min(index, 5),
              from: Offset(0, fresh ? -90 : -16),
              turn: fresh ? .04 : 0,
              curve: Moves.bouncy,
              child: Hero(
                tag: 'found-${item.id}',
                child: ThingPicture(item.what, tone: item.tone, size: 110),
              ),
            ),
            _Swinging(
              seed: stableHash(item.id),
              child: LuggageTag(
                child: Column(
                  children: [
                    Text(
                      item.what,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.label.weight(660),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      claimed ? 'Someone asked' : Fmt.ago(item.at, now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.tiny.tint(Hues.slipInkSoft),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

/// What an empty shelf shows: the spider that lives there.
class _Lodger extends StatelessWidget {
  const _Lodger();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      children: [
        const Spider(),
        _Swinging(
          seed: 3,
          child: LuggageTag(
            child: Column(
              children: [
                Text('A spider', style: T.label.weight(660)),
                const SizedBox(height: 2),
                Text('lives here', style: T.tiny.tint(Hues.slipInkSoft)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lets a tag swing a little on its string.
class _Swinging extends StatelessWidget {
  const _Swinging({required this.seed, required this.child});
  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Sway(
    pivot: Alignment.topCenter,
    turn: (t) => math.sin(t * 1.1 + seed % 7) * .018,
    child: child,
  );
}

/// A wooden back wall and one thick board at [board] pixels from the top.
class ShelfPainter extends CustomPainter {
  ShelfPainter({required this.night, required this.board, this.top = false});
  final bool night;
  final double board;

  /// Whether this is the topmost board, with the edge of the cupboard above it.
  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    Color at(Color c) => night ? Color.lerp(c, const Color(0xFF120C20), .42)! : c;
    final w = size.width, h = size.height;
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = at(const Color(0xFF8A5238)));
    // Planks of the back wall.
    for (var i = 0; i < 6; i++) {
      final x = w * i / 6;
      canvas
        ..drawRect(
          Rect.fromLTWH(x, 0, w / 6 - 1.6, h),
          p..color = at(i.isEven ? const Color(0xFF925A3E) : const Color(0xFF8C5539)),
        )
        ..drawLine(
          Offset(x + w / 12, h * (.1 + i % 3 * .12)),
          Offset(x + w / 12, h * (.34 + i % 3 * .12)),
          p
            ..color = at(const Color(0xFF7D4931))
            ..strokeWidth = 1.4,
        );
    }
    // The dark under the board above, and the light on the wall.
    canvas
      ..drawRect(Rect.fromLTWH(0, 0, w, 16), p..color = const Color(0x3D1C0F14))
      ..drawRect(Rect.fromLTWH(0, 16, w, 10), p..color = const Color(0x1F1C0F14))
      ..drawRect(Rect.fromLTWH(0, board - 9, w, 11), p..color = at(const Color(0xFFD99A63)))
      ..drawRect(Rect.fromLTWH(0, board + 2, w, 13), p..color = at(const Color(0xFFBF7B49)))
      ..drawRect(Rect.fromLTWH(0, board + 2, w, 2), p..color = at(const Color(0xFFEBB884)))
      ..drawRect(Rect.fromLTWH(0, board + 15, w, 9), p..color = const Color(0x471C0F14));
    // The sides of the cupboard.
    for (final x in [0.0, w - 13]) {
      canvas
        ..drawRect(Rect.fromLTWH(x, 0, 13, h), p..color = at(const Color(0xFFC9854F)))
        ..drawRect(
          Rect.fromLTWH(x == 0 ? 10.5 : x, 0, 2.5, h),
          p..color = at(const Color(0xFF9F6238)),
        );
    }
    if (top) {
      canvas
        ..drawRect(Rect.fromLTWH(0, 0, w, 13), p..color = at(const Color(0xFFD99A63)))
        ..drawRect(Rect.fromLTWH(0, 10.5, w, 2.5), p..color = at(const Color(0xFF9F6238)));
    }
  }

  @override
  bool shouldRepaint(ShelfPainter old) =>
      old.night != night || old.board != board || old.top != top;
}
