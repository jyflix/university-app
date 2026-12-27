import '../../../../core/core.dart';
import 'pick_page.dart';
import 'typing.dart';

/// The list of your conversations.
class ThreadsPage extends StatelessWidget {
  const ThreadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    final me = context.me;
    final talks = chat.of(me.id);
    final waiting = talks.where((t) => t.unread(me.id) > 0).length;
    return CampusPage(
      title: 'Messages',
      lead: talks.isEmpty
          ? null
          : (waiting == 0
                ? 'Nobody is waiting for an answer.'
                : '${Fmt.plural(waiting, 'person is', 'people are')} waiting for you.'),
      footer: CampusButton(
        'Write to someone',
        icon: Icons.edit_rounded,
        onTap: () => context.push(const PickPage()),
      ),
      children: [
        if (talks.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
              title: 'No conversations yet',
              line: 'Write to anyone on campus. They answer when they are free.',
            ),
          ),
        for (final (i, t) in talks.indexed)
          Appear(
            key: ValueKey(t.id),
            index: i,
            child: _TalkRow(
              person: context.campus.people.byId(t.other(me.id)),
              last: t.lines.last,
              mine: t.lines.last.fromId == me.id,
              unread: t.unread(me.id),
              typing: chat.typing.contains('${t.id}:${t.other(me.id)}'),
              rule: i < talks.length - 1,
              onTap: () => context.openLink(AppLink(LinkKind.thread, t.id)),
            ),
          ),
      ],
    );
  }
}

class _TalkRow extends StatelessWidget {
  const _TalkRow({
    required this.person,
    required this.last,
    required this.mine,
    required this.unread,
    required this.typing,
    required this.rule,
    required this.onTap,
  });
  final Person person;
  final ChatLine last;
  final bool mine;
  final int unread;
  final bool typing;
  final bool rule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final fresh = unread > 0;
    final when = sameDay(last.at, now) ? Fmt.time(last.at) : Fmt.day(last.at, now);
    return Press(
      onTap: onTap,
      give: .985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FaceAvatar.of(person, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            person.styled,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.lead.weight(fresh ? 740 : 600).tint(h.ink),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(when, style: T.tiny.tint(fresh ? h.bloomText : h.inkSoft)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Swap(
                            child: typing
                                ? Padding(
                                    key: const ValueKey('typing'),
                                    padding: const EdgeInsets.only(top: 3),
                                    child: TypingPetals(person.role),
                                  )
                                : Text(
                                    mine ? 'You: ${last.text}' : last.text,
                                    key: ValueKey(last.at),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.body
                                        .size(15)
                                        .weight(fresh ? 580 : 440)
                                        .tint(fresh ? h.ink : h.inkSoft),
                                  ),
                          ),
                        ),
                        if (fresh) ...[
                          const SizedBox(width: 12),
                          CountBadge(unread, fill: h.bloom, ink: h.onBloom),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
