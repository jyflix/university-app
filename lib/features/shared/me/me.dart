import '../../../core/core.dart';
import 'card/card_page.dart';
import 'help/alert_page.dart';
import 'help/call_page.dart';
import 'help/sos_page.dart';
import 'inbox/inbox_page.dart';
import 'messages/thread_page.dart';
import 'messages/threads_page.dart';
import 'settings/settings_page.dart';

/// The page for a [link] to something every role has: card, inbox, messages,
/// calls, settings and help. Null when the link leads somewhere else.
Widget? mePage(BuildContext context, AppLink link) => switch (link.kind) {
  LinkKind.call => link.id == null ? null : CallPage(context.campus.people.byId(link.id!)),
  LinkKind.write => link.id == null ? const ThreadsPage() : ThreadPage(withId: link.id),
  LinkKind.card => const CardPage(),
  LinkKind.inbox => const InboxPage(),
  LinkKind.thread => link.id == null ? const ThreadsPage() : ThreadPage(id: link.id),
  LinkKind.settings => const SettingsPage(),
  LinkKind.sos => const SosPage(),
  LinkKind.alert => switch (link.id) {
    final id? => AlertPage(id: id),
    _ => const SosPage(),
  },
  _ => null,
};
