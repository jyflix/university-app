import '../../../../core/core.dart';
import 'role_list.dart';

/// The page where somebody who is signed in changes to another role.
class SwitchPage extends StatelessWidget {
  const SwitchPage({super.key});

  @override
  Widget build(BuildContext context) => CampusPage(
    title: 'Switch role',
    children: [RoleList(here: context.me.role)],
  );
}
