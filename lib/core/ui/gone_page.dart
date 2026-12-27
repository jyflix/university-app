import 'package:material_ui/material_ui.dart';

import '../campus/link.dart';
import 'empty.dart';
import 'links.dart';
import 'page.dart';

/// Where a link leads once its item has gone.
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

  /// Where to go instead.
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
