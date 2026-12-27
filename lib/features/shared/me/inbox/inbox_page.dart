import '../../../../core/core.dart';
import 'mail_row.dart';
import 'petal_fall.dart';

/// Everything the campus told you, newest first.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final inbox = context.watch<InboxStore>();
    final now = context.watchNow();
    final me = context.me;
    final all = inbox.of(me.id);
    final fresh = all.where((i) => !i.read).length;
    final days = <DateTime, List<InboxItem>>{};
    for (final i in all) {
      days.putIfAbsent(dateOnly(i.at), () => []).add(i);
    }
    final talks = context.watch<ChatStore>().unread(me.id);
    return PetalFall(
      child: CampusPage(
        title: 'Inbox',
        gutter: 14,
        actions: [
          RoundButton(
            Icons.forum_rounded,
            label: 'Messages',
            badge: talks,
            onTap: () => context.openLink(const AppLink(LinkKind.thread)),
          ),
        ],
        children: [
          if (all.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: EmptyState(
                title: 'Nothing has landed yet',
                line: 'When someone signs, stamps or sends something for you, it shows up here.',
              ),
            ),
          for (final (n, MapEntry(key: day, value: items)) in days.entries.indexed) ...[
            Padding(
              key: ValueKey(day),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: SectionHead(
                Fmt.day(day, now),
                top: n == 0 ? 6 : Gap.section,
                // Keeps the heading as tall as before once "Read all" has gone.
                trailing: n == 0 && fresh == 0 ? const SizedBox(height: 30) : null,
                action: n == 0 && fresh > 0 ? 'Read all' : null,
                onAction: () {
                  Buzz.tap(context);
                  inbox.markAllRead(me.id);
                },
              ),
            ),
            for (final (i, item) in items.indexed)
              Padding(
                key: ValueKey(item.id),
                padding: const EdgeInsets.only(top: 9),
                child: Appear(
                  index: i + n,
                  child: MailRow(
                    item,
                    read: item.read,
                    onRead: () => inbox.markRead(item.id),
                    onOpen: () => context.openLink(item.link!),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
