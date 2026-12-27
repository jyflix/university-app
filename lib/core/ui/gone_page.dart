import 'package:material_ui/material_ui.dart';

import '../campus/link.dart';
import 'empty.dart';
import 'links.dart';
import 'page.dart';

/// The page a link opens when the item it points to no longer exists.
class GonePage extends StatelessWidget {
  const GonePage({
    super.key,
    required this.title,
    required this.line,
    required this.action,
    required this.link,
  });
  final String title;
  final String line;

  /// Label of the button that opens [link], the place to go instead.
  final String action;
  final AppLink link;

  @override
  Widget build(BuildContext context) => CampusPage(
    title: title,
    children: [
      EmptyState(
        title: line,
        line: 'It was here when the link was made.',
        action: action,
        onAction: () {
          Navigator.of(context).pop();
          context.openLink(link);
        },
      ),
    ],
  );
}
