import '../../../core/core.dart';
import '../alarm/alarm_page.dart';
import '../classes/classes_page.dart';
import '../pulse/parts.dart';
import 'in_tray.dart';
import 'notice_page.dart';

/// Farhan's desk: what waits for a decision, the pads for writing something
/// new, and what was decided lately.
class DeskPage extends StatelessWidget {
  const DeskPage({super.key});

  @override
  Widget build(BuildContext context) {
    final waiting = decisions(context);
    final emergency = context.watch<SafetyStore>().emergency;
    return CampusPage(title: 'Desk', children: [
      if (emergency != null) ...[const SizedBox(height: 6), _AlarmOn(emergency)],
      if (waiting.isEmpty)
        const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: EmptyState(title: 'The desk is clear', line: 'The next letter or certificate lands in the tray here.'))
      else ...[
        const SizedBox(height: 8),
        InTray(waiting),
      ],
      const SectionHead('Write something'),
      PadTray([
        Pad('A notice', icon: Icons.push_pin_rounded, paper: Paper.white, onTap: writeNotice),
        Pad('The alarm', icon: Icons.notifications_active_rounded, paper: Paper.pink, onTap: (sheet) => sheet.pushPaper(const AlarmPage(), paper: Paper.pink)),
        Pad('A class change', icon: Icons.meeting_room_rounded, paper: Paper.buff, onTap: (sheet) => sheet.pushPaper(const ClassesPage(), paper: Paper.buff)),
      ]),
      const _Lately(),
    ]);
  }
}

/// Stays on top of the desk while the alarm is on.
class _AlarmOn extends StatelessWidget {
  const _AlarmOn(this.emergency);
  final Emergency emergency;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, all = context.campus.people.all.length;
    return Press(
      onTap: () => context.push(const AlarmPage()),
      give: .98,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: h.badWash, shape: Corners.soft()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Icon(Icons.notifications_active_rounded, color: h.bad),
            const SizedBox(width: 14),
            Expanded(child: Text('The alarm is on. ${emergency.safe.length} of $all people are safe.', style: T.lead)),
            Icon(Icons.chevron_right_rounded, color: h.inkSoft),
          ]),
        ),
      ),
    );
  }
}

/// The last few decisions, newest first.
class _Lately extends StatelessWidget {
  const _Lately();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow(), people = context.campus.people;
    final done = [
      for (final l in context.watch<LeaveStore>().all)
        if (l.decidedAt case final at?) (at: at, who: people.byId(l.personId), what: 'Leave, ${Fmt.plural(l.days, 'day')}', good: l.status == LeaveStatus.approved, link: AppLink(LinkKind.leave, l.id)),
      for (final p in context.watch<PaperStore>().all)
        if (p.decidedAt case final at?) (at: at, who: people.byId(p.studentId), what: p.kind.label, good: p.status == PaperStatus.sealed, link: AppLink(LinkKind.paper, p.id)),
    ]..sort((a, b) => b.at.compareTo(a.at));
    if (done.isEmpty) return const SizedBox.shrink();
    final few = done.take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Decided lately'),
      for (final (i, d) in few.indexed)
        CampusRow(
          leading: FaceAvatar.of(d.who),
          title: d.who.styled,
          sub: '${d.what}, ${Fmt.ago(d.at, now)}',
          rule: i < few.length - 1,
          onTap: () => context.openLink(d.link),
          trailing: d.link.kind == LinkKind.paper && d.good ? const GoldSeal(size: 38, ribbons: false) : Pill(d.good ? 'Granted' : (d.link.kind == LinkKind.paper ? 'Refused' : 'Declined'), tone: d.good ? PillTone.good : PillTone.bad, icon: d.good ? Icons.check_rounded : Icons.close_rounded),
        ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: CampusButton('All leave', tone: Tone.quiet, onTap: () => context.openLink(const AppLink(LinkKind.leave)))),
        const SizedBox(width: 10),
        Expanded(child: CampusButton('All papers', tone: Tone.quiet, onTap: () => context.openLink(const AppLink(LinkKind.paper)))),
      ]),
    ]);
  }
}
