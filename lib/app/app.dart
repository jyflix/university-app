import '../core/core.dart';
import '../core/motion/touch_room.dart';
import '../features/shared/me/emergency.dart';
import '../features/shared/shared_module.dart';
import 'curtain.dart';
import 'dissolve.dart';
import 'registry.dart';
import 'role_shell.dart';
import 'welcome/garden.dart';
import 'wide_frame.dart';

class CampusApp extends StatefulWidget {
  const CampusApp({super.key, required this.campus, required this.session, this.newDay = false, this.alive = true});
  final Campus campus;
  final Session session;

  /// The day of last time was put away when the app was opened.
  final bool newDay;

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
  late final _homecoming = _Homecoming(_turnDay);

  /// Kept, because a theme that is made again counts as another one, and then
  /// everything on screen is built again.
  final _themes = <(Role?, Brightness), ThemeData>{};
  ThemeData _theme(Role? role, Brightness brightness) => _themes[(role, brightness)] ??= campusTheme(role, brightness);

  @override
  void reassemble() {
    super.reassemble();
    _themes.clear();
  }

  /// When the app was last left.
  DateTime? _left;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.campus.clock.addListener(_turnDay);
    if (widget.alive) _wake();
    if (widget.newDay) afterFrame(this, _sayNewDay);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.campus.clock.removeListener(_turnDay);
    if (widget.alive) {
      _live.stop();
      widget.campus.clock.stop();
    }
    super.dispose();
  }

  void _wake() {
    final campus = widget.campus, nav = _nav.currentState;
    campus.clock.start();
    _live.start();
    _slept = campus.over && _left != null && campus.clock.now.difference(_left!).inMinutes > 60;
    if (_slept && nav != null && nav.canPop()) {
      nav.popUntil((r) => r.isFirst);
    } else {
      _turnDay();
    }
  }

  /// Whoever comes back the next morning does not know what they were doing, so
  /// their pages are closed and nothing is waited for. After a few minutes away
  /// over midnight they do.
  bool _slept = false;

  /// Whether a new day would take something out of somebody's hands: the word
  /// where to go, a bus on the road, a tree that grows, food that is on its way.
  bool get _busy {
    final c = widget.campus, role = widget.session.role;
    if (c.safety.emergency != null) return true;
    if (role == Role.transport) return c.transit.trip(c.transit.routeOf(Cast.driver)!.id).status == TripStatus.running;
    return role == Role.student && (c.grove.growing != null || c.canteen.liveOrderOf(Cast.student) != null);
  }

  /// Starts the new day once midnight has passed, as soon as no page is open
  /// and nobody is in the middle of something.
  void _turnDay() {
    if (!mounted || !widget.campus.over || (_nav.currentState?.canPop() ?? false) || (_busy && !_slept)) return;
    _slept = false;
    widget.campus.reset();
    _sayNewDay();
  }

  void _sayNewDay() {
    final at = _nav.currentContext;
    if (at != null && widget.session.signedIn) say(at, 'A new day on campus. Everything starts afresh.', icon: Icons.wb_twilight_rounded);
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
        _left = widget.campus.clock.now;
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
    final news = widget.campus.inbox.markSeen(widget.session.me.id, link);
    _nav.currentState!.push(MaterialPageRoute<void>(settings: RouteSettings(name: '$link'), builder: (_) => news ? Fresh(child: page) : page));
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
            navigatorObservers: [_homecoming],
            title: University.name,
            debugShowCheckedModeBanner: false,
            theme: _theme(session.role, Brightness.light),
            darkTheme: _theme(session.role, Brightness.dark),
            themeMode: session.look,
            // A new role comes behind the curtain, a new look with [Dissolve].
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: const _Root(),
            builder: (context, page) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  disableAnimations: media.disableAnimations || session.calm,
                  textScaler: media.textScaler.clamp(minScaleFactor: .9, maxScaleFactor: 1.4),
                ),
                child: TouchHost(
                  child: Dissolve(
                    look: Theme.brightnessOf(context),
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
                ),
              );
            },
          ),
        ),
      );
}

/// Calls [onHome] when somebody is back at the tabs and the page they came from
/// is out of sight.
class _Homecoming extends NavigatorObserver {
  _Homecoming(this.onHome);
  final VoidCallback onHome;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is TransitionRoute && (previousRoute?.isFirst ?? false)) route.completed.then((_) => onHome());
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final role = context.select<Session, Role?>((s) => s.role);
    return role == null ? const Garden() : RoleShell(key: ValueKey(role), role: role);
  }
}
