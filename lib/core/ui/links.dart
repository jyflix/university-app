import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/inbox.dart';
import '../campus/link.dart';
import '../campus/people.dart';
import '../campus/session.dart';
import 'module.dart';

/// What on the screen turns into the curtain between two roles: the flower that
/// grows until it covers everything, and the face that goes to the middle.
/// Both as they lie on the whole screen.
typedef TakeOff = ({Rect flower, Rect face});

/// Where the widget with [key] lies on the whole screen.
Rect placeOnScreen(GlobalKey key) {
  final box = key.currentContext!.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Lets any widget open any item on campus without knowing which screen shows
/// it. The app shell decides, because a pass looks different to a student and
/// to a warden.
class LinkScope extends InheritedWidget {
  const LinkScope({
    super.key,
    required this.open,
    this.travel,
    this.deeds = const [],
    required super.child,
  });
  final void Function(BuildContext context, AppLink link) open;

  /// Moves to another role behind a flower that fills the screen. Null signs
  /// out, and leads to the list of roles.
  final void Function(Role? role, {AppLink? open, TakeOff? from})? travel;

  /// What the role signed in can do, for the search.
  final List<Deed> deeds;

  static LinkScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LinkScope>();

  @override
  bool updateShouldNotify(LinkScope old) => old.open != open;
}

extension CampusNavigation on BuildContext {
  /// Opens a page over the tabs.
  Future<R?> push<R>(Widget page) =>
      Navigator.of(this).push<R>(MaterialPageRoute(builder: (_) => page));

  /// Opens the screen that shows [link] for the role signed in.
  void openLink(AppLink link) => LinkScope.maybeOf(this)?.open(this, link);

  /// The settings of a route whose page shows [link]. By its name the app knows
  /// what is on the screen: news about it does not drop in, and what was said
  /// about it before counts as read.
  RouteSettings shown(AppLink link) {
    read<InboxStore>().markSeen(read<Session>().me.id, link);
    return RouteSettings(name: '$link');
  }

  /// Goes on from a form to what became of it. [page] shows [link] and takes
  /// the place of the form, so the way back stays short.
  void goOn(AppLink link, Widget page) =>
      Navigator.of(this)
          .pushReplacement(MaterialPageRoute<void>(settings: shown(link), builder: (_) => page));

  /// Shows who somebody is, where they are now and how to reach them.
  void showPerson(Person p) => openLink(AppLink(LinkKind.person, p.id));

  /// Rings somebody. The call is played on this phone, and says so.
  void call(Person p) => openLink(AppLink(LinkKind.call, p.id));

  /// Opens the conversation with somebody, or an empty one to begin.
  void writeTo(Person p) => openLink(AppLink(LinkKind.write, p.id));

  /// Signs in as [role] and opens [open] there.
  void switchTo(Role role, {AppLink? open, TakeOff? from}) {
    final travel = LinkScope.maybeOf(this)?.travel;
    travel == null ? read<Session>().enter(role, open: open) : travel(role, open: open, from: from);
  }

  /// Signs out, back to the list of roles.
  void signOut() {
    final travel = LinkScope.maybeOf(this)?.travel;
    travel == null ? read<Session>().leave() : travel(null);
  }
}
