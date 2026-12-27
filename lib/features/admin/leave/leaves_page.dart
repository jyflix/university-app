import 'dart:math' as math;

import '../../../core/core.dart';
import '../desk/note.dart';

/// All leave letters: the ones that wait, who is away in the next two weeks,
/// and what was decided before.
class LeavesPage extends StatelessWidget {
  const LeavesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LeaveStore>();
    final now = context.watchNow();
    final people = context.campus.people;
    final waiting = [...store.pending]..sort((a, b) => a.askedAt.compareTo(b.askedAt));
    final done = [
      for (final l in store.all)
        if (l.status != LeaveStatus.pending) l,
    ]..sort((a, b) => b.from.compareTo(a.from));
    return CampusPage(
      title: 'Leave',
      children: [
        if (waiting.isEmpty)
          const EmptyState(
            title: 'No letter waits',
            line: 'When someone asks for leave, it lands here.',
            compact: true,
          )
        else
          for (final (i, l) in waiting.indexed)
            Padding(
              key: ValueKey(l.id),
              padding: const EdgeInsets.only(top: 12),
              child: Appear(
                index: i,
                child: LeaveNote(
                  l,
                  onTap: (sheet) => sheet.openLink(AppLink(LinkKind.leave, l.id)),
                ),
              ),
            ),
        const SectionHead('The next two weeks'),
        _AwayPlan(
          from: dateOnly(now),
          leaves: [
            for (final l in store.all)
              if (l.status != LeaveStatus.declined) l,
          ],
        ),
        if (done.isNotEmpty) const SectionHead('Decided'),
        for (final (i, l) in done.take(20).indexed)
          CampusRow(
            key: ValueKey(l.id),
            leading: FaceAvatar.of(people.byId(l.personId)),
            title: people.byId(l.personId).styled,
            sub:
                '${l.days == 1 ? Fmt.date(l.from) : '${Fmt.dayMonth(l.from)} to ${Fmt.dayMonth(l.to)}'}, ${l.reason}',
            trailing: l.status == LeaveStatus.approved
                ? const Pill('Granted', tone: PillTone.good, icon: Icons.check_rounded)
                : const Pill('Declined', tone: PillTone.bad, icon: Icons.close_rounded),
            rule: i < done.length - 1,
            onTap: () => context.openLink(AppLink(LinkKind.leave, l.id)),
          ),
      ],
    );
  }
}

/// Fourteen days across, one strip of buff paper for everybody who is away.
/// Letters that still wait are drawn as an outline.
class _AwayPlan extends StatelessWidget {
  const _AwayPlan({required this.from, required this.leaves});
  final DateTime from;
  final List<Leave> leaves;
  static const _days = 14;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    DateTime day(int i) => DateTime(from.year, from.month, from.day + i);
    final shown = [
      for (final l in leaves)
        if (!l.to.isBefore(from) && l.from.isBefore(day(_days))) l,
    ]..sort((a, b) => a.from.compareTo(b.from));
    if (shown.isEmpty) return Text('Everyone is here.', style: T.body.tint(h.inkSoft));
    return LayoutBuilder(
      builder: (context, box) {
        final step = box.maxWidth / _days;
        return Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < _days; i++)
                  Expanded(
                    child: MediaQuery.withNoTextScaling(
                      child: Column(
                        children: [
                          Text(Fmt.weekdayShort(day(i))[0], style: T.tiny.tint(h.inkSoft)),
                          Text(
                            '${day(i).day}',
                            style: T.figureSmall.tint(i == 0 ? h.bloomText : h.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final l in shown)
              Builder(
                builder: (context) {
                  final who = context.campus.people.byId(l.personId);
                  final a = daysBetween(from, l.from).clamp(0, _days - 1),
                      b = daysBetween(from, l.to).clamp(0, _days - 1);
                  final waits = l.status == LeaveStatus.pending;
                  return Press(
                    onTap: () => context.openLink(AppLink(LinkKind.leave, l.id)),
                    label: '${who.styled}, ${Fmt.date(l.from)}${waits ? ', not decided yet' : ''}',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: 48,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 23,
                              child: Container(height: 1, color: h.line),
                            ),
                            Positioned(
                              left: a * step + 2,
                              width: math.max(34, (b - a + 1) * step - 4),
                              top: 7,
                              height: 34,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: waits ? h.ground : Paper.buff.of(context),
                                  border: Border.all(color: const Color(0xFFC9A55F), width: 2),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                            Positioned(
                              left: a * step + 2 + (math.max(34, (b - a + 1) * step - 4) - 24) / 2,
                              top: 12,
                              child: FaceAvatar.of(who, size: 24),
                            ),
                            Positioned(
                              left: b > 8 ? 0 : math.max((b + 1) * step, a * step + 36) + 8,
                              right: b > 8 ? _days * step - a * step + 8 : 0,
                              top: 0,
                              bottom: 0,
                              child: Align(
                                alignment: b > 8 ? Alignment.centerRight : Alignment.centerLeft,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(color: h.ground),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Text(
                                      '${who.first}${waits ? ', asked' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: T.small.tint(h.inkSoft),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
