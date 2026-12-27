import '../../../core/core.dart';
import '../ask/poll_bars.dart';
import '../register/register_hands.dart';

/// Whatever waits for the teacher, as a pile of slips: registers left open, marks
/// that students question, sheets to mark, leave without an answer, and the
/// visitors and parcels at the gate.
class TeacherDesk extends StatelessWidget {
  const TeacherDesk({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    final me = context.me;
    final now = context.watchNow();
    final live = c.timetable.teacherNowOrNext(me.id, now);
    final open = [
      for (final s in context.watch<AttendanceStore>().openRegisters(me.id))
        if (s.id != live?.id || s.start.isAfter(now)) s,
    ];
    final work = context.watch<WorkStore>();
    final leave = context
        .watch<LeaveStore>()
        .of(me.id)
        .where((l) => l.status == LeaveStatus.pending);
    final gate = context.watch<GateStore>();
    final visitors = [
      for (final v in gate.visitors)
        if (v.hostId == me.id &&
            (v.status == VisitorStatus.expected || v.status == VisitorStatus.inside))
          v,
    ];

    return SlipPile(
      title: 'On your desk',
      slips: [
        for (final s in open)
          Press(
            key: ValueKey('open-${s.id}'),
            onTap: () => context.openLink(AppLink(LinkKind.register, s.id)),
            give: .98,
            child: SlipNote(
              paper: Paper.buff,
              icon: Icons.fact_check_rounded,
              title: 'Register, ${s.slot.section}',
              line: '${Fmt.dayTime(s.start, now)}. Still open.',
              figure:
                  '${c.attendance.registerFor(s).marks.length}/${c.people.section(s.slot.section).length}',
            ),
          ),
        for (final (s, who) in context.watch<AttendanceStore>().questioned(me.id))
          Press(
            key: ValueKey('query-${s.id}-$who'),
            onTap: () => showMark(context, s, c.people.byId(who)),
            give: .98,
            child: SlipNote(
              paper: Paper.buff,
              icon: Icons.front_hand_rounded,
              title:
                  'Was ${c.people.byId(who).first} ${c.attendance.markOf(who, s) == Mark.late ? 'on time' : 'there'}?',
              line: 'They say so. ${s.slot.section}, ${Fmt.dayTimeIn(s.start, now)}',
            ),
          ),
        for (final a in work.byTeacher(me.id))
          if (work.unmarked(a.id).length case final n when n > 0)
            Press(
              key: ValueKey('mark-${a.id}'),
              onTap: () => context.openLink(AppLink(LinkKind.work, a.id)),
              give: .98,
              child: SlipNote(
                paper: Paper.white,
                icon: Icons.edit_note_rounded,
                title: a.title,
                line: '${a.section}, ${Fmt.plural(n, 'sheet')} to mark',
                figure: '$n',
              ),
            ),
        for (final l in leave)
          Press(
            key: ValueKey('leave-${l.id}'),
            onTap: () => context.openLink(AppLink(LinkKind.leave, l.id)),
            give: .98,
            child: SlipNote(
              paper: Paper.buff,
              icon: Icons.beach_access_rounded,
              title:
                  'Leave, ${l.days == 1 ? Fmt.dayMonth(l.from) : '${Fmt.dayMonth(l.from)} to ${Fmt.dayMonth(l.to)}'}',
              line: 'Waiting for the registrar’s seal',
            ),
          ),
        for (final v in visitors)
          Press(
            key: ValueKey('visitor-${v.id}'),
            onTap: () => context.openLink(AppLink(LinkKind.visitor, v.id)),
            give: .98,
            child: VisitorSlip(v, compact: true),
          ),
        for (final p in gate.parcelsFor(me.id).where((p) => p.waiting))
          Press(
            key: ValueKey('parcel-${p.id}'),
            onTap: () => context.openLink(AppLink(LinkKind.parcel, p.id)),
            give: .98,
            child: ParcelSlip(p, showCode: true),
          ),
      ],
    );
  }
}

/// Questions a class is answering at this moment.
class RunningPolls extends StatelessWidget {
  const RunningPolls({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    final running = [
      for (final p in context.watch<PollStore>().all)
        if (p.byId == me.id && p.open) p,
    ];
    if (running.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        const SectionHead('They are answering'),
        for (final p in running)
          Padding(
            key: ValueKey(p.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.poll, p.id)),
              give: .98,
              child: PollCard(p),
            ),
          ),
      ],
    );
  }
}

/// Days off: what is left, what is agreed, and how to ask.
class LeaveRow extends StatelessWidget {
  const LeaveRow({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LeaveStore>();
    final me = context.me;
    final now = context.watchNow();
    final mine = store.of(me.id);
    bool ahead(Leave l) => !l.to.isBefore(dateOnly(now));
    final next = mine.where((l) => l.status == LeaveStatus.approved && ahead(l)).firstOrNull;
    // Only the newest request counts here. A refusal before it is old news.
    final turnedDown = mine.firstOrNull?.status == LeaveStatus.declined && ahead(mine.first)
        ? mine.first
        : null;
    final asked = mine.where((l) => l.status == LeaveStatus.pending).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Leave'),
        CampusRow(
          leading: const GlyphDisc(Icons.beach_access_rounded),
          title: '${Fmt.plural(store.balance(me.id), 'day')} left this year',
          sub: turnedDown != null
              ? 'Declined for ${Fmt.dayMonth(turnedDown.from)}${turnedDown.declineReason == null ? '' : '. ${turnedDown.declineReason}'}'
              : next != null
              ? 'Away ${next.days == 1 ? Fmt.onDay(next.from, now) : 'from ${Fmt.date(next.from)} to ${Fmt.date(next.to)}'}'
              : asked > 0
              ? '${asked == 1 ? 'One request is' : '$asked requests are'} with the registrar'
              : 'Ask, and name who takes your classes',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          onTap: () => context.openLink(AppLink(LinkKind.leave, turnedDown?.id)),
          rule: false,
        ),
      ],
    );
  }
}
