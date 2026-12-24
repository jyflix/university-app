import '../../../core/core.dart';
import 'events/event_page.dart';
import 'events/events_page.dart';
import 'found/found_page.dart';
import 'found/shelf_page.dart';
import 'map/map_page.dart';
import 'notices/board_page.dart';
import 'notices/notice_page.dart';

export 'campus_tab.dart';

/// Pages about places, events, notices and lost things.
Widget? placesPage(BuildContext context, AppLink link) => switch (link) {
      AppLink(kind: LinkKind.map, :final id) => MapPage(open: id),
      AppLink(kind: LinkKind.event, id: null) => const EventsPage(),
      AppLink(kind: LinkKind.event, :final id?) => EventPage(id),
      AppLink(kind: LinkKind.notice, id: null) => const BoardPage(),
      AppLink(kind: LinkKind.notice, :final id?) => NoticePage(id),
      AppLink(kind: LinkKind.found, id: null) => const ShelfPage(),
      AppLink(kind: LinkKind.found, :final id?) => FoundPage(id),
      _ => null,
    };
