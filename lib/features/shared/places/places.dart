import '../../../core/core.dart';
import '../bus/bus_page.dart';
import 'events/event_page.dart';
import 'events/events_page.dart';
import 'found/found_page.dart';
import 'found/shelf_page.dart';
import 'map/map_page.dart';
import 'notices/board_page.dart';
import 'notices/notice_page.dart';
import 'people/people_page.dart';

export 'campus_tab.dart';

/// The page for a [link] to a place, a bus, an event, a notice or a lost thing.
/// Null for any other link.
Widget? placesPage(BuildContext context, AppLink link) => switch (link) {
  AppLink(kind: LinkKind.map, :final id) => MapPage(open: id),
  AppLink(kind: LinkKind.trip, :final id) => BusPage(
    routeId: TransitStore.routes.any((r) => r.id == id) ? id : null,
  ),
  AppLink(kind: LinkKind.event, id: null) => const EventsPage(),
  AppLink(kind: LinkKind.event, :final id?) => EventPage(id),
  AppLink(kind: LinkKind.notice, id: null) => const BoardPage(),
  AppLink(kind: LinkKind.notice, :final id?) => NoticePage(id),
  AppLink(kind: LinkKind.found, id: null) => const ShelfPage(),
  AppLink(kind: LinkKind.found, :final id?) => FoundPage(id),
  AppLink(kind: LinkKind.person, id: null) => const PeoplePage(),
  AppLink(kind: LinkKind.person || LinkKind.call || LinkKind.write, id: _?)
      when !context.campus.has(link) =>
    const GonePage(
      title: 'People',
      line: 'Nobody by that name is here any more',
      action: 'See everyone',
      link: AppLink(LinkKind.person),
    ),
  _ => null,
};
