import '../../../../core/core.dart';
import 'notice_sheet.dart';

/// One notice, off the board and unfolded. Opening it marks it read.
class NoticePage extends StatefulWidget {
  const NoticePage(this.id, {super.key});
  final String id;

  @override
  State<NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<NoticePage> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !context.campus.board.notices.any((n) => n.id == widget.id)) return;
      context.campus.board.read(widget.id, context.me.id);
    });
  }

  /// With motion off this is called while the page is still being built.
  void _unfolded() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) setState(() => _open = true);
  });

  /// Everyone, or the roles it was written for. Guardians are not on campus.
  static String _audience(Notice n) {
    if (n.audience.isEmpty ||
        n.audience.length == Role.values.length - 1 && !n.audience.contains(Role.guardian)) {
      return 'For everyone on campus';
    }
    if (n.section case final section?) {
      return n.audience.contains(Role.guardian)
          ? 'For $section and their guardians'
          : 'For $section';
    }
    final who = Fmt.list([for (final r in n.audience) _many(r)]);
    return n.floor == null ? 'For $who' : '${HostelStore.floorName(n.floor!)}. For $who';
  }

  static String _many(Role r) => switch (r) {
    Role.cafeteria => 'the kitchen',
    Role.security => 'security',
    Role.admin => 'the registrar',
    Role.admissions => 'admissions',
    Role.transport => 'drivers',
    Role.accounts => 'accounts',
    Role.health => 'the health centre',
    Role.facilities => 'facilities',
    _ => '${r.label.toLowerCase()}s',
  };

  Future<void> _takeDown(Notice n) async {
    final sure = await confirm(
      context,
      title: 'Take it down?',
      line: 'Nobody will see “${n.title}” any more.',
      yes: 'Take it down',
    );
    if (!sure || !mounted) return;
    final board = context.campus.board;
    Navigator.of(context).pop();
    board.removeNotice(n.id);
  }

  /// The next one takes the place of this one, so that the way back stays
  /// short.
  void _next(Notice n) => context.goOn(AppLink(LinkKind.notice, n.id), NoticePage(n.id));

  @override
  Widget build(BuildContext context) {
    final board = context.watch<BoardStore>();
    final n = board.notices.where((n) => n.id == widget.id).firstOrNull;
    if (n == null) {
      return const GonePage(
        title: 'Taken down',
        line: 'This notice is no longer on the board.',
        action: 'See the board',
        link: AppLink(LinkKind.notice),
      );
    }
    final h = context.hues;
    final now = context.watchNow();
    final people = context.campus.people;
    final by = people.byId(n.byId);
    final me = context.me;
    final admin = me.role == Role.admin;
    final readers = n.readBy.where((id) => id != n.byId).length;
    final unread = [
      for (final x in board.noticesFor(me))
        if (x.id != n.id && !x.readBy.contains(me.id)) x,
    ];
    return CampusPage(
      title: switch (n.kind) {
        NoticeKind.general => 'Notice',
        NoticeKind.classes => 'Class notice',
        NoticeKind.exam => 'Exam notice',
        NoticeKind.hostel => 'Hostel notice',
        NoticeKind.event => 'Event notice',
        NoticeKind.urgent => 'Urgent notice',
      },
      footer: admin
          ? Row(
              children: [
                Expanded(
                  child: CampusButton(
                    n.pinned ? 'Unpin' : 'Pin to the top',
                    icon: Icons.push_pin_rounded,
                    onTap: () => board.setPinned(n.id, !n.pinned),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CampusButton('Take it down', tone: Tone.quiet, onTap: () => _takeDown(n)),
                ),
              ],
            )
          : (me.id == n.byId
                ? CampusButton('Take it down', tone: Tone.quiet, onTap: () => _takeDown(n))
                : null),
      children: [
        const SizedBox(height: 18),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Unfold(
              onDone: _unfolded,
              child: Slip(
                paper: Paper.white,
                padding: const EdgeInsets.fromLTRB(22, 34, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(n.title, style: T.title.size(27).tint(Hues.slipInk)),
                    const SizedBox(height: 14),
                    Text(n.body, style: T.body.size(17).tint(Hues.slipInk).copyWith(height: 1.46)),
                    const SizedBox(height: 24),
                    Signature(by.name, signed: _open),
                    const DottedRule(),
                    const SizedBox(height: 6),
                    Text('${by.styled}, ${by.title}', style: T.small.tint(Hues.slipInkSoft)),
                  ],
                ),
              ),
            ),
            Positioned(
              top: -17,
              left: 0,
              right: 0,
              child: Center(child: NoticePin(by.role, size: 40)),
            ),
          ],
        ),
        for (final d in LinkScope.maybeOf(context)!.deeds)
          if (d.title == n.deed)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Builder(
                builder: (row) => CampusButton(d.title, icon: d.icon, onTap: () => d.go(row)),
              ),
            ),
        const SizedBox(height: 22),
        Row(
          children: [
            FaceAvatar.of(by, size: 44),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pinned up ${Fmt.ago(n.at, now)}', style: T.lead),
                  const SizedBox(height: 2),
                  Text(_audience(n), style: T.small.tint(h.inkSoft)),
                ],
              ),
            ),
          ],
        ),
        if (admin || me.id == n.byId) ...[
          const SizedBox(height: 16),
          Text(
            readers == 0
                ? 'Nobody else has opened it yet.'
                : 'Opened by ${Fmt.plural(readers, 'other person', 'other people')} so far.',
            style: T.body.tint(h.inkSoft),
          ),
        ],
        if (unread.isNotEmpty) ...[
          const SectionHead('Not read yet'),
          for (final (i, x) in unread.take(3).indexed)
            CampusRow(
              key: ValueKey(x.id),
              leading: SizedBox(
                width: 34,
                child: Center(child: NoticePin(people.byId(x.byId).role, size: 30)),
              ),
              title: x.title,
              sub: '${people.byId(x.byId).first}, ${Fmt.ago(x.at, now)}',
              trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
              onTap: () => _next(x),
              rule: i < unread.length - 1 && i < 2,
            ),
        ],
      ],
    );
  }
}
