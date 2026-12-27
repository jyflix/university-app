import '../../../core/core.dart';

/// The teacher and the warden, for a guardian to write to, each with the last
/// line of their chat.
class PeopleToAsk extends StatelessWidget {
  const PeopleToAsk({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    final people = context.campus.people;
    final me = context.me;
    final who = [
      (people.persona(Role.teacher), 'For anything in class'),
      (people.persona(Role.warden), 'For anything at ${University.hostel}'),
    ];
    return Column(
      children: [
        for (final (i, (p, about)) in who.indexed)
          CampusRow(
            leading: FaceAvatar.of(p, size: 46),
            title: p.styled,
            sub: switch (chat.threads
                .where(
                  (t) =>
                      t.members.contains(me.id) && t.members.contains(p.id) && t.lines.isNotEmpty,
                )
                .firstOrNull
                ?.lines
                .last) {
              final l? => '${l.fromId == me.id ? 'You: ' : ''}${l.text}',
              null => about,
            },
            trailing: Icon(Icons.chat_bubble_rounded, size: 21, color: context.hues.bloomText),
            onTap: () => context.writeTo(p),
            rule: i == 0,
          ),
      ],
    );
  }
}
