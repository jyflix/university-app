import '../../../core/core.dart';
import '../medicines/medicines_page.dart';
import '../room/room_scene.dart';
import 'patient_file.dart';
import 'waited.dart';

/// The doctor's day: the room, whoever is in it, and everybody who is not yet.
class QueuePage extends StatelessWidget {
  const QueuePage({super.key, this.pushed = false});

  /// Opened over the tabs, with a way back.
  final bool pushed;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final people = context.campus.people;
    final queue = health.queue, inside = health.inRoom, next = queue.firstOrNull;
    final booked = health.withStatus(VisitStatus.booked)..sort((a, b) => a.at.compareTo(b.at));
    final seen = [for (final v in health.withStatus(VisitStatus.done)) if (sameDay(v.seenAt!, now)) v]..sort((a, b) => b.seenAt!.compareTo(a.seenAt!));
    final ink = IndoorLight.of(context).ink;
    final line = inside != null ? '${people.byId(inside.personId).first} is in' : (next == null ? 'All quiet' : '${people.byId(next.personId).first} is next');
    final headline = SceneTitle(
      line,
      // The doorway needs its room, so a long name is written smaller.
      size: line.length > 15 ? 34 * 15 / line.length : 34,
      below: switch ((inside, next)) {
        (_?, null) => 'Nobody else is waiting',
        (_?, _) => '${Fmt.plural(queue.length, 'person', 'people')} outside',
        (null, null) => booked.isEmpty ? 'The cat is in charge' : '${people.byId(booked.first.personId).first} comes at ${Fmt.time(booked.first.at)}',
        (null, final v?) => 'Token ${v.token}, ${waitedLine(v, now)}',
      },
      ink: ink,
    );
    void note() => context.openLink(AppLink(LinkKind.visit, health.inRoom?.id));
    final list = [
      const SizedBox(height: 20),
      if (inside != null) ...[
        PatientFile(inside, key: ValueKey(inside.id)),
        const SizedBox(height: 16),
        CampusButton('Write the note', icon: Icons.edit_note_rounded, onTap: note),
      ] else if (next != null)
        CampusButton('Next, please', icon: Icons.meeting_room_rounded, onTap: () {
          Buzz.tap(context);
          context.campus.health.callNext();
        })
      else
        Text('The next person who sits down on the bench shows up here.', style: T.body.tint(context.hues.inkSoft)),
      if (queue.isNotEmpty) ...[
        const SectionHead('On the bench'),
        for (final v in queue) _Row(v, sub: v.reason, trailing: waited(v, now) == 0 ? 'Just came' : Fmt.span(Duration(minutes: waited(v, now))), rule: v != queue.last),
      ],
      if (booked.isNotEmpty) ...[
        const SectionHead('Booked'),
        for (final v in booked) _Row(v, sub: v.reason, trailing: Fmt.time(v.at), rule: v != booked.last),
      ],
      SectionHead('Seen today', trailing: seen.isEmpty ? null : Text('${seen.length}', style: T.figureSmall.tint(context.hues.inkSoft))),
      if (seen.isEmpty) Text('Nobody yet.', style: T.body.tint(context.hues.inkSoft)),
      for (final v in seen) _Row(v, sub: v.note ?? v.reason, trailing: Fmt.time(v.seenAt!), rule: v != seen.last),
    ];
    RoomScene scene(double clear) => RoomScene(clear: clear, onNote: note, onShelf: () => context.push(const MedicinesPage()));
    if (pushed) {
      return ScenePage(title: 'Queue', height: 456, ink: ink, edge: SceneEdge.flat, headline: IgnorePointer(child: headline), scene: (_, _) => scene(SceneTitle.clearOf(context, headline)), children: list);
    }
    return SceneHome(
      title: 'Queue',
      height: 456,
      ink: ink,
      edge: SceneEdge.flat,
      headline: IgnorePointer(child: headline),
      scene: scene(SceneTitle.clearOf(context, headline)),
      children: list,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.visit, {required this.sub, required this.trailing, required this.rule});
  final Visit visit;
  final String sub;
  final String trailing;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(visit.personId);
    return CampusRow(
      key: ValueKey(visit.id),
      title: who.name,
      sub: sub,
      leading: FaceAvatar.of(who),
      trailing: Text(trailing, style: T.figureSmall.size(15.5).tint(context.hues.inkSoft)),
      rule: rule,
      onTap: () => context.openLink(AppLink(LinkKind.visit, visit.id)),
    );
  }
}
