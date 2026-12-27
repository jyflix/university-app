import '../../../../core/core.dart';
import 'role_list.dart';

/// The list of roles for somebody who is signed in.
class SwitchPage extends StatelessWidget {
  const SwitchPage({super.key});

  @override
  Widget build(BuildContext context) => CampusPage(
    title: 'Switch role',
    children: [RoleList(here: context.me.role)],
  );
}
