import '../../core/core.dart';
import 'me/me.dart';
import 'places/places.dart';
import 'requests/requests.dart';

export 'places/people/person_sheet.dart' show showPersonSheet;

/// The last tab of every role: things that belong to everybody.
final campusTab = RoleTab(
  label: 'Campus',
  icon: Icons.park_outlined,
  activeIcon: Icons.park_rounded,
  builder: (_) => const CampusTab(),
);

/// The page every role sees for [link], unless its module has its own.
Widget? sharedPage(BuildContext context, AppLink link) =>
    placesPage(context, link) ?? mePage(context, link) ?? requestsPage(context, link);
