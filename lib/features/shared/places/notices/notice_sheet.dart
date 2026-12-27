import 'dart:math' as math;

import '../../../../core/core.dart';
import 'notice_page.dart';

/// Roles that may put something on the board.
const mayPin = {
  Role.teacher,
  Role.warden,
  Role.admin,
  Role.librarian,
  Role.health,
  Role.cafeteria,
  Role.transport,
};

/// The icon of each kind of notice.
extension NoticeKindLook on NoticeKind {
  IconData get icon => switch (this) {
    NoticeKind.general => Icons.campaign_rounded,
    NoticeKind.classes => Icons.co_present_rounded,
    NoticeKind.exam => Icons.edit_note_rounded,
    NoticeKind.hostel => Icons.night_shelter_rounded,
    NoticeKind.event => Icons.celebration_rounded,
    NoticeKind.urgent => Icons.priority_high_rounded,
  };
}

/// A notice as a sheet of paper, held up by one small blossom: the flower of
/// whoever pinned it. It hangs a little askew, always by the same amount.
class NoticeSheet extends StatelessWidget {
  const NoticeSheet(this.notice, {super.key, required this.unread, this.lines = 2, this.lift = .7});
  final Notice notice;
  final bool unread;

  /// How many lines of the text to show. With 0 there is only the title.
  final int lines;
  final double lift;

  double get _tilt => ((stableHash(notice.id) % 100) / 100 - .5) * .042;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final by = context.campus.people.byId(notice.byId);
    final h = context.hues;
    return Press(
      // The page grows out of this very sheet.
      onTap: () => context.pushPaper(NoticePage(notice.id), paper: Paper.white),
      give: .97,
      child: Transform.rotate(
        angle: _tilt,
        alignment: Alignment.topCenter,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Slip(
              paper: Paper.white,
              lift: lift,
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    notice.title,
                    style: T.lead.size(17).weight(unread ? 720 : 560).tint(Hues.slipInk),
                  ),
                  if (lines > 0) ...[
                    const SizedBox(height: 5),
                    Text(
                      notice.body,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: T.small.size(14).tint(Hues.slipInkSoft),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (unread) const _New(),
                      if (notice.kind == NoticeKind.urgent)
                        const Icon(Icons.priority_high_rounded, size: 16, color: Hues.stampRed),
                      Text(
                        '${by.first}, ${Fmt.ago(notice.at, now)}',
                        style: T.tiny.tint(Hues.slipInkSoft),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: -13,
              left: 0,
              right: 0,
              child: Align(
                alignment: Alignment(((stableHash('${notice.id}p') % 100) / 100 - .5) * .5, 0),
                child: NoticePin(by.role),
              ),
            ),
            if (notice.pinned)
              Positioned(
                right: 8,
                top: 8,
                child: Semantics(
                  label: 'Pinned to the top',
                  child: Icon(
                    Icons.push_pin_rounded,
                    size: 15,
                    color: h.dark ? const Color(0xFFB3260C) : Hues.stampRed,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The blossom that holds a notice.
class NoticePin extends StatelessWidget {
  const NoticePin(this.role, {super.key, this.size = 28});
  final Role role;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: const Color(0x52160E22),
          blurRadius: 5,
          spreadRadius: -size * .24,
          offset: Offset(1, size * .2),
        ),
      ],
    ),
    child: Blossom(RoleLook.of(role).flower, size: size),
  );
}

class _New extends StatelessWidget {
  const _New();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(color: Color(0xFFB3260C), shape: StadiumBorder()),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 2.5, 8, 2),
      child: Text('New', style: T.tiny.weight(700).tint(Colors.white)),
    ),
  );
}

/// The first notices of the board, for the Campus tab.
class NoticeStrip extends StatelessWidget {
  const NoticeStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final board = context.watch<BoardStore>();
    final me = context.me;
    final all = board.noticesFor(me);
    bool unread(Notice n) => !n.readBy.contains(me.id);
    final top = [...all]
      ..sort(
        (a, b) => a.pinned != b.pinned
            ? (a.pinned ? -1 : 1)
            : (unread(a) != unread(b) ? (unread(a) ? -1 : 1) : b.at.compareTo(a.at)),
      );
    final waiting = board.unreadNotices(me);
    return GlideColumn(
      children: [
        SectionHead(
          waiting == 0 ? 'Notices' : Fmt.plural(waiting, 'new notice'),
          action: 'The board',
          onAction: () => context.openLink(const AppLink(LinkKind.notice)),
        ),
        const SizedBox(height: 6),
        if (all.isEmpty)
          Text(
            'Nothing is pinned up. When something is, it shows here first.',
            style: T.body.tint(context.hues.inkSoft),
          )
        else
          for (final (i, n) in top.take(math.min(2, all.length)).indexed)
            Padding(
              key: ValueKey(n.id),
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Appear(
                index: i,
                child: NoticeSheet(n, unread: unread(n)),
              ),
            ),
      ],
    );
  }
}
