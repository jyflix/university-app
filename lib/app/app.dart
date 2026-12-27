import 'dart:ui' show PointerDeviceKind;

import '../core/core.dart';
import '../core/motion/touch_room.dart';
import '../features/shared/me/emergency.dart';
import '../features/shared/shared_module.dart';
import 'curtain.dart';
import 'dissolve.dart';
import 'registry.dart';
import 'role_shell.dart';
import 'welcome/roles_page.dart';
import 'wide_frame.dart';

/// The whole app: the theme, the navigator with its pages, and the layers that
/// lie above them. It also decides when a new day begins on campus.
class CampusApp extends StatefulWidget {
  const CampusApp({
    super.key,
    required this.campus,
    required this.session,
    this.newDay = false,
    this.alive = true,
  });
  final Campus campus;
  final Session session;

  /// Whether a day has passed since the app was last used, so that the campus
  /// started afresh when it was opened.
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
  final _roles = GlobalKey<RolesPageState>();
  late final _live = LiveCampus(widget.campus, widget.session);
  late final _over = _OverTheTabs(_turnDay);

  /// A mouse beside a tablet pulls pages the way a finger does.
  static final _pull = const MaterialScrollBehavior().copyWith(
    dragDevices: PointerDeviceKind.values.toSet(),
  );

  /// The themes made so far. A theme that is made again does not count as the
  /// same one, and everything on screen would be built again.
  final _themes = <(Role?, Brightness), ThemeData>{};
  ThemeData _theme(Role? role, Brightness brightness) =>
      _themes[(role, brightness)] ??= campusTheme(role, brightness);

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
    final campus = widget.campus;
    campus.clock.start();
    _live.start();
    // After more than an hour away nobody remembers what they were doing, so
    // their pages are closed and the new day starts at once. Whoever was away
    // for a few minutes over midnight can finish first.
    final slept =
        campus.over && _left != null && campus.clock.now.difference(_left!).inMinutes > 60;
    if (slept) _over.clear();
    _turnDay(slept: slept);
  }

  /// Whether a new day would interrupt something: an emergency, a bus on the
  /// road, a tree that is growing, or an order of food that is not done yet.
  bool get _busy {
    final c = widget.campus, role = widget.session.role;
    if (c.safety.emergency != null) return true;
    if (role == Role.transport) {
      return c.transit.trip(c.transit.routeOf(Cast.driver)!.id).status == TripStatus.running;
    }
    return role == Role.student &&
        (c.grove.growing != null || c.canteen.liveOrderOf(Cast.student) != null);
  }

  /// Starts the new day once midnight has passed, as soon as no page lies over
  /// the tabs and nothing would be interrupted. With [slept] it does not wait for
  /// what is still running.
  void _turnDay({bool slept = false}) {
    if (!mounted ||
        !widget.campus.over ||
        (_nav.currentState?.canPop() ?? false) ||
        _over.leaving ||
        (_busy && !slept)) {
      return;
    }
    widget.campus.reset();
    _sayNewDay();
  }

  void _sayNewDay() {
    final at = _nav.currentContext;
    if (at != null && widget.session.signedIn) {
      say(at, 'A new day on campus. Everything starts afresh.', icon: Icons.wb_twilight_rounded);
    }
  }

  /// The emergency message lies above the navigator, so it gets the back button
  /// first. While the curtain is on the screen, the button does nothing.
  @override
  Future<bool> didPopRoute() async =>
      (_emergency.currentState?.back() ?? false) || (_curtain.currentState?.travelling ?? false);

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
    // A conversation is one page, whether it was opened as such or by naming
    // the person.
    final talk = link.kind == LinkKind.thread
        ? widget.campus.chat.threads.where((t) => t.id == link.id).firstOrNull
        : null;
    return name == '$link' ||
        talk != null && name == '${AppLink(LinkKind.write, talk.other(widget.session.me.id))}';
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
    final page =
        (widget.campus.has(link) ? moduleFor(role).pageFor?.call(at, link) : null) ??
        sharedPage(at, link);
    if (page == null) return;
    final news = widget.campus.inbox.markSeen(widget.session.me.id, link);
    final settings = RouteSettings(name: '$link');
    Widget build(BuildContext _) => news ? Fresh(child: page) : page;
    _nav.currentState!.push(
      _curtain.currentState!.travelling
          ? _BehindTheCurtain(settings: settings, builder: build)
          : MaterialPageRoute<void>(settings: settings, builder: build),
    );
  }

  void _travel(Role? role, {AppLink? open, TakeOff? from}) {
    final session = widget.session, flower = role ?? session.role ?? Role.student;
    _curtain.currentState!.travel(
      flower: flower,
      named: role != null,
      from: from,
      into: role == null ? () => _roles.currentState?.spotOf(flower) : null,
      change: () {
        _over.clear();
        role == null ? session.leave() : session.enter(role, open: open);
      },
    );
  }

  @override
  Widget build(BuildContext context) => CampusScope(
    campus: widget.campus,
    session: widget.session,
    child: Consumer<Session>(
      builder: (context, session, _) => MaterialApp(
        navigatorKey: _nav,
        navigatorObservers: [_over],
        title: University.name,
        debugShowCheckedModeBanner: false,
        theme: _theme(session.role, Brightness.light),
        darkTheme: _theme(session.role, Brightness.dark),
        themeMode: session.look,
        // A new role comes behind the curtain, a new look with [Dissolve].
        themeAnimationStyle: AnimationStyle.noAnimation,
        scrollBehavior: _pull,
        home: _Root(roles: _roles),
        builder: (context, page) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              // Android and the iPhone each have their own setting for less motion.
              disableAnimations: media.disableAnimations || media.reduceMotion || session.calm,
              textScaler: media.textScaler.clamp(minScaleFactor: .9, maxScaleFactor: 1.4),
            ),
            // For the buttons at the bottom of the screen, and for pages that do
            // not set a style of their own.
            child: AnnotatedRegion(
              value: overlayFor(onDark: context.hues.dark),
              child: TouchHost(
                child: Dissolve(
                  look: Theme.brightnessOf(context),
                  child: WideFrame(
                    role: session.role ?? session.last ?? Role.student,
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
                              child: ToastHost(
                                person: session.role == null ? null : session.me,
                                onScreen: _onTop,
                                child: page!,
                              ),
                            ),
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

/// A page that opens behind the curtain, where nobody can see it. It is there
/// at once, without a transition, and closes like any other.
class _BehindTheCurtain extends MaterialPageRoute<void> {
  _BehindTheCurtain({required super.settings, required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;
}

/// Keeps track of the pages that lie over the tabs.
class _OverTheTabs extends NavigatorObserver {
  _OverTheTabs(this.onHome);

  /// Called when the last page has slid out of sight and only the tabs are left.
  final VoidCallback onHome;
  final _pages = <Route<dynamic>>[];

  /// Pages that are closed and still on their way out of sight.
  final _closing = <Route<dynamic>>{};
  bool get leaving => _closing.isNotEmpty;

  /// Takes all pages away at once, without a transition. When the role changes,
  /// a page that slides out slowly would show the next person what is not theirs.
  void clear() => _pages.reversed.toList().forEach(navigator!.removeRoute);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _pages.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _pages.remove(route);
    if (route is! TransitionRoute) return;
    _closing.add(route);
    route.completed.then((_) {
      _closing.remove(route);
      if (_pages.isEmpty && !leaving) onHome();
    });
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _pages.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (at >= 0 && newRoute != null) _pages[at] = newRoute;
  }
}

/// The page at the bottom of the navigator: the list of roles, or the tabs of
/// the role that is signed in.
class _Root extends StatelessWidget {
  const _Root({required this.roles});
  final GlobalKey<RolesPageState> roles;

  @override
  Widget build(BuildContext context) {
    final role = context.select<Session, Role?>((s) => s.role);
    return role == null ? RolesPage(key: roles) : RoleShell(key: ValueKey(role), role: role);
  }
}
