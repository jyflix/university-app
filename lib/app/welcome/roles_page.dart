import '../../core/core.dart';
import '../../features/shared/me/roles/role_list.dart';
import '../curtain.dart';
import 'bouquet.dart';

/// The first page as long as nobody is signed in: the list of roles. When the
/// app has just been opened, a [Bouquet] brings it.
class RolesPage extends StatefulWidget {
  const RolesPage({super.key});

  @override
  State<RolesPage> createState() => RolesPageState();
}

/// Public, so that the curtain can ask for the badge it shrinks into with
/// [spotOf].
class RolesPageState extends State<RolesPage> with SingleTickerProviderStateMixin {
  final _list = GlobalKey<RoleListState>();
  late final _time = AnimationController(vsync: this, duration: Bouquet.length)
    ..addStatusListener(_done);
  late final _rows = CurvedAnimation(parent: _time, curve: Bouquet.rows);

  /// Whether the flowers of the [Bouquet] bring the list, and whether they are
  /// still on their way.
  bool _brought = false, _busy = false;

  /// Whether the list is built. When the app has just been opened, that waits for
  /// the second frame, so that the first one is quick.
  bool _ready = true;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    // Whoever has just signed out comes through the curtain and sees no bouquet.
    if (context.calm || (context.findAncestorStateOfType<CurtainState>()?.travelling ?? false)) {
      _time.value = 1;
      return;
    }
    _brought = _busy = true;
    _ready = false;
    afterFrame(this, () => setState(() => _ready = true));
    _time.forward();
  }

  void _done(AnimationStatus status) {
    if (_busy && status.isCompleted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _rows.dispose();
    _time.dispose();
    super.dispose();
  }

  /// Brings the flowers to their places quickly when the screen is touched, so
  /// nobody has to wait for them.
  void _hurry() {
    if (_busy) {
      _time.animateTo(1, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  /// Where the badge of [role] is on the screen.
  Rect spotOf(Role role) => _list.currentState!.spotOf(role);

  Offset? _rowOf(Role role) {
    final list = _list.currentState;
    return list == null
        ? null
        : (context.findRenderObject()! as RenderBox).globalToLocal(list.spotOf(role).center);
  }

  @override
  Widget build(BuildContext context) {
    final page = CampusPage(
      front: true,
      title: 'Choose your role',
      lead: '${University.name}, ${University.town}',
      children: [RoleList(key: _list, arrival: _rows, carried: _brought)],
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _hurry(),
      child: Stack(
        children: [
          // A row can be tapped as soon as it is to be seen.
          if (_ready)
            Positioned.fill(
              key: const ValueKey('list'),
              child: AnimatedBuilder(
                animation: _rows,
                child: page,
                builder: (_, page) => IgnorePointer(ignoring: _rows.value == 0, child: page),
              ),
            ),
          if (_busy)
            Positioned.fill(
              key: const ValueKey('flowers'),
              child: IgnorePointer(
                child: Bouquet(time: _time, rowOf: _rowOf),
              ),
            ),
        ],
      ),
    );
  }
}
