import '../../../core/core.dart';

typedef _Line = ({DateTime at, IconData icon, String what, String more, AppLink? link});

/// What somebody did lately, newest first, as far as it is the registrar's
/// business: the gate, passes, leave, papers, notices and repairs.
class Lately extends StatelessWidget {
  const Lately(this.who, {super.key});
  final Person who;

  static const _most = 8;

  List<_Line> _lines(BuildContext context, DateTime now) {
    final id = who.id, jobs = context.watch<JobStore>().all;
    // After a day and a half only the date matters.
    String when(DateTime at) =>
        now.difference(at).inHours < 36 ? Fmt.dayTimeIn(at, now) : Fmt.onDay(at, now);
    String asked(DateTime at, String state) => 'Asked ${when(at)}, $state';
    return [
      for (final e in context.watch<GateStore>().of(id))
        (
          at: e.at,
          icon: e.into ? Icons.login_rounded : Icons.logout_rounded,
          what: e.into ? 'Came in' : 'Went out',
          more: '${Fmt.dayTime(e.at, now)}, ${e.gate}',
          link: null,
        ),
      for (final p in context.watch<OutpassStore>().of(id))
        (
          at: p.requestedAt,
          icon: Icons.confirmation_number_rounded,
          what: 'Outpass to ${p.destination}',
          more: asked(p.requestedAt, _pass(p.status)),
          link: AppLink(LinkKind.outpass, p.id),
        ),
      for (final l in context.watch<LeaveStore>().of(id))
        (
          at: l.askedAt,
          icon: Icons.event_busy_rounded,
          what: '${Fmt.plural(l.days, 'day')} of leave',
          more: asked(l.askedAt, switch (l.status) {
            LeaveStatus.pending => 'not decided yet',
            LeaveStatus.approved => 'granted',
            LeaveStatus.declined => 'declined',
          }),
          link: AppLink(LinkKind.leave, l.id),
        ),
      for (final p in context.watch<PaperStore>().of(id))
        (
          at: p.at,
          icon: Icons.workspace_premium_rounded,
          what: p.kind.label,
          more: asked(p.at, switch (p.status) {
            PaperStatus.asked => 'not sealed yet',
            PaperStatus.sealed => 'sealed',
            PaperStatus.refused => 'declined',
          }),
          link: AppLink(LinkKind.paper, p.id),
        ),
      for (final n in context.watch<BoardStore>().notices)
        if (n.byId == id)
          (
            at: n.at,
            icon: Icons.push_pin_rounded,
            what: n.title,
            more: 'Pinned up ${when(n.at)}',
            link: AppLink(LinkKind.notice, n.id),
          ),
      for (final j in jobs)
        if (j.raisedBy == id)
          (
            at: j.raisedAt,
            icon: Icons.handyman_rounded,
            what: j.title,
            more: 'Asked ${when(j.raisedAt)}, ${j.place}',
            link: AppLink(LinkKind.job, j.id),
          ),
      for (final j in jobs)
        if (j.assigneeId == id)
          if (j.doneAt case final at?)
            (
              at: at,
              icon: Icons.build_rounded,
              what: j.title,
              more: 'Fixed ${when(at)}, ${j.place}',
              link: AppLink(LinkKind.job, j.id),
            ),
    ]..sort((a, b) => b.at.compareTo(a.at));
  }

  static String _pass(PassStatus s) => switch (s) {
    PassStatus.requested => 'not signed yet',
    PassStatus.consented => 'not stamped yet',
    PassStatus.approved => 'stamped',
    PassStatus.out => 'out now',
    PassStatus.returned => 'back again',
    PassStatus.declined => 'declined',
    PassStatus.cancelled => 'taken back',
  };

  @override
  Widget build(BuildContext context) {
    final h = context.hues, lines = _lines(context, context.watchNow()).take(_most).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Lately'),
        if (lines.isEmpty)
          Text('Nothing on record for ${who.first}.', style: T.body.tint(h.inkSoft)),
        for (final (i, l) in lines.indexed)
          CampusRow(
            leading: GlyphDisc(l.icon),
            title: l.what,
            sub: l.more,
            rule: i < lines.length - 1,
            onTap: l.link == null ? null : () => context.openLink(l.link!),
            trailing: l.link == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          ),
      ],
    );
  }
}
