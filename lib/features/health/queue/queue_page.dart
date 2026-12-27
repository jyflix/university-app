import '../../../core/core.dart';
import '../../shared/me/help/alert_strip.dart';
import '../files/files_page.dart';
import '../medicines/medicines_page.dart';
import '../room/room_scene.dart';
import 'patient_file.dart';
import 'waited.dart';

/// The doctor's home screen: the painted room, whoever is in it, everybody who
/// waits or has booked, and who was seen today.
class QueuePage extends StatelessWidget {
  const QueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final people = context.campus.people;
    final queue = health.queue, inside = health.inRoom, next = queue.firstOrNull;
    final booked = health.withStatus(VisitStatus.booked)..sort((a, b) => a.at.compareTo(b.at));
    final seen = [
      for (final v in health.withStatus(VisitStatus.done))
        if (sameDay(v.seenAt!, now)) v,
    ]..sort((a, b) => b.seenAt!.compareTo(a.seenAt!));
    final ink = IndoorLight.of(context).ink;
    final line = inside != null
        ? '${people.byId(inside.personId).first} is in'
        : (next == null ? 'All quiet' : '${people.byId(next.personId).first} is next');
    final headline = SceneTitle(
      line,
      oneLine: true,
      below: switch ((inside, next)) {
        (_?, null) => 'Nobody else is waiting',
        (_?, _) => '${Fmt.plural(queue.length, 'person', 'people')} outside',
        (null, null) =>
          booked.isEmpty
              ? 'The cat is in charge'
              : '${people.byId(booked.first.personId).first} comes ${Fmt.dayTimeIn(booked.first.at, now)}',
        (null, final v?) => 'Token ${v.token}, ${waitedLine(v, now)}',
      },
      ink: ink,
    );
    void note() => context.openLink(AppLink(LinkKind.visit, health.inRoom?.id));
    return SceneHome(
      title: 'Queue',
      height: 470,
      picture: 236,
      ink: ink,
      edge: SceneEdge.flat,
      headline: headline,
      actions: [
        SceneAction(
          Icons.folder_shared_rounded,
          'Find a file',
          () => context.push(const FilesPage()),
        ),
      ],
      scene: RoomScene(
        clear: SceneTitle.clearOf(context, headline),
        onNote: note,
        onShelf: () => context.push(const MedicinesPage()),
      ),
      children: [
        const AlertStrip(),
        const OutageLine('clinic'),
        const SizedBox(height: 20),
        if (inside != null) ...[
          CampusButton('Write the note', icon: Icons.edit_note_rounded, onTap: note),
          const SizedBox(height: 18),
          PatientFile(inside, key: ValueKey(inside.id)),
        ] else if (next != null)
          CampusButton(
            'Next, please',
            icon: Icons.meeting_room_rounded,
            onTap: () {
              Buzz.tap(context);
              context.campus.health.callNext();
            },
          )
        else
          Text(
            'The next person who sits down on the bench shows up here.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        if (queue.isNotEmpty) ...[
          const SectionHead('On the bench'),
          for (final v in queue)
            _Row(
              v,
              key: ValueKey(v.id),
              sub: v.reason,
              trailing: waited(v, now) == 0
                  ? 'Just came'
                  : Fmt.span(Duration(minutes: waited(v, now))),
              rule: v != queue.last,
            ),
        ],
        if (booked.isNotEmpty) ...[
          const SectionHead('Booked'),
          for (final v in booked)
            _Row(
              v,
              key: ValueKey(v.id),
              sub: v.reason,
              trailing:
                  '${sameDay(v.at, now) ? '' : '${Fmt.weekdayShort(v.at)} '}${Fmt.time(v.at)}',
              rule: v != booked.last,
            ),
        ],
        SectionHead(
          'Seen today',
          trailing: seen.isEmpty
              ? null
              : Text('${seen.length}', style: T.figureSmall.tint(context.hues.inkSoft)),
        ),
        if (seen.isEmpty) Text('Nobody yet.', style: T.body.tint(context.hues.inkSoft)),
        for (final v in seen)
          _Row(
            v,
            key: ValueKey(v.id),
            sub: v.note ?? v.reason,
            trailing: Fmt.time(v.seenAt!),
            rule: v != seen.last,
          ),
      ],
    );
  }
}

/// One visit in a list. A touch opens it.
class _Row extends StatelessWidget {
  const _Row(
    this.visit, {
    super.key,
    required this.sub,
    required this.trailing,
    required this.rule,
  });
  final Visit visit;
  final String sub;
  final String trailing;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(visit.personId);
    return CampusRow(
      title: who.name,
      sub: sub,
      leading: FaceAvatar.of(who),
      trailing: Text(trailing, style: T.figureSmall.size(15.5).tint(context.hues.inkSoft)),
      rule: rule,
      onTap: () => context.openLink(AppLink(LinkKind.visit, visit.id)),
    );
  }
}
