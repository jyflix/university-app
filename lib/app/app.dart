import '../core/core.dart';
import '../core/motion/touch_room.dart';
import '../features/shared/me/emergency.dart';
import '../features/shared/shared_module.dart';
import 'curtain.dart';
import 'registry.dart';
import 'role_shell.dart';
import 'welcome/garden.dart';
import 'wide_frame.dart';

class CampusApp extends StatefulWidget {
  const CampusApp({super.key, required this.campus, required this.session, this.alive = true});
  final Campus campus;
  final Session session;

  /// Lets time pass and other people act. Off in tests.
  final bool alive;

  @override
  State<CampusApp> createState() => _CampusAppState();
}

class _CampusAppState extends State<CampusApp> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();
  final _curtain = GlobalKey<CurtainState>();
  final _emergency = GlobalKey<EmergencyHostState>();
  late final _live = LiveCampus(widget.campus, widget.session);
  late DateTime _day = widget.campus.clock.today;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.alive) _wake();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.alive) {
      _live.stop();
      widget.campus.clock.stop();
    }
    super.dispose();
  }

  void _wake() {
    // Left open overnight: start the new day fresh.
    if (!sameDay(_day, widget.campus.clock.today)) {
      _day = widget.campus.clock.today;
      widget.campus.open();
    }
    widget.campus.clock.start();
    _live.start();
  }

  /// The message that covers everything lies above the navigator, so it is
  /// asked about the back button first.
  @override
  Future<bool> didPopRoute() async => _emergency.currentState?.back() ?? false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.alive) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _wake();
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _live.stop();
        widget.campus.clock.stop();
        widget.campus.saveNow();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  /// Whether the page on top is the one that shows [link].
  bool _onTop(AppLink link) {
    String? name;
    _nav.currentState?.popUntil((r) {
      name = r.settings.name;
      return true;
    });
    return name == '$link';
  }

  /// Opens the page that shows [link] to the role signed in. The shared pages
  /// say so when the thing itself is gone.
  void _open(BuildContext _, AppLink link) {
    final role = widget.session.role;
    final at = _nav.currentContext;
    if (role == null || at == null || _onTop(link)) return;
    if (link.kind == LinkKind.person && link.id != null && widget.campus.has(link)) {
      showPersonSheet(at, widget.campus.people.byId(link.id!));
      return;
    }
    final page = (widget.campus.has(link) ? moduleFor(role).pageFor?.call(at, link) : null) ?? sharedPage(at, link);
    if (page == null) return;
    _nav.currentState!.push(MaterialPageRoute<void>(settings: RouteSettings(name: '$link'), builder: (_) => page));
  }

  void _travel(Role? role, {AppLink? open, Offset? from, double radius = 0}) {
    final session = widget.session;
    void home() => _nav.currentState!.popUntil((r) => r.isFirst);
    if (role != null) {
      _curtain.currentState!.travel(
        flower: role,
        from: from == null ? null : (from, radius),
        change: () {
          home();
          session.enter(role, open: open);
        },
      );
    } else {
      _curtain.currentState!.travel(
        flower: session.role ?? Role.student,
        named: false,
        into: Garden.flowerSpot(_nav.currentContext!),
        change: () {
          home();
          session.leave();
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) => CampusScope(
        campus: widget.campus,
        session: widget.session,
        child: Consumer<Session>(
          builder: (context, session, _) => MaterialApp(
            navigatorKey: _nav,
            title: University.name,
            debugShowCheckedModeBanner: false,
            theme: campusTheme(session.role, Brightness.light),
            darkTheme: campusTheme(session.role, Brightness.dark),
            themeMode: session.look,
            home: const _Root(),
            builder: (context, page) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  disableAnimations: media.disableAnimations || session.calm,
                  textScaler: media.textScaler.clamp(minScaleFactor: .9, maxScaleFactor: 1.4),
                ),
                child: TouchHost(
                  child: WideFrame(
                    role: session.role,
                    child: Ambient(
                      child: LinkScope(
                        open: _open,
                        travel: _travel,
                        deeds: session.role == null ? const [] : moduleFor(session.role!).deeds,
                        child: Material(
                          type: MaterialType.transparency,
                          child: EmergencyHost(
                            key: _emergency,
                            child: Curtain(
                              key: _curtain,
                              child: ToastHost(person: session.role == null ? null : session.me, onScreen: _onTop, child: page!),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final role = context.select<Session, Role?>((s) => s.role);
    return role == null ? const Garden() : RoleShell(key: ValueKey(role), role: role);
  }
}
