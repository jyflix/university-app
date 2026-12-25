import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/inbox.dart';
import '../campus/link.dart';
import '../design/theme.dart';
import 'buttons.dart';
import 'links.dart';

/// Opens the messages. It hangs in the upper right corner of every tab.
class InboxBell extends StatelessWidget {
  const InboxBell({super.key, this.fill, this.ink});
  final Color? fill;
  final Color? ink;

  @override
  Widget build(BuildContext context) => RoundButton(
        Icons.notifications_rounded,
        label: 'Inbox',
        badge: context.watch<InboxStore>().unread(context.me.id),
        onTap: () => context.openLink(const AppLink(LinkKind.inbox)),
        fill: fill,
        ink: ink,
      );
}
