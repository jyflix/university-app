import '../../../core/core.dart';

/// The last tab of every role: the map, the notice board and what is on.
class CampusTab extends StatelessWidget {
  const CampusTab({super.key});

  @override
  Widget build(BuildContext context) => const CampusPage(title: 'Campus');
}

/// Pages about places, events, notices and lost things.
Widget? placesPage(BuildContext context, AppLink link) => null;
