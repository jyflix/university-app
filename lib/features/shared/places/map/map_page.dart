import 'dart:async';
import 'dart:math' as math;

import '../../../../core/core.dart';
import '../search/search_page.dart';
import 'camera_mover.dart';
import 'campus_life.dart';
import 'campus_view.dart';
import 'layout.dart';
import 'place_panel.dart';
import 'place_springs.dart';

/// The scene the map opens out of: its place on the page, and the view it has
/// of the campus.
typedef MapWindow = ({Rect rect, Camera view});

/// Opens the map out of the scene on the Campus tab. The land grows down over
/// the page while the camera flies in from exactly the same view, and goes
/// back the same way.
class MapRoute extends PageRouteBuilder<void> {
  MapRoute({String? open, required MapWindow Function() window, ValueChanged<String?>? onChoose})
    : super(
        settings: RouteSettings(name: '${AppLink(LinkKind.map, open)}'),
        transitionDuration: const Duration(milliseconds: 820),
        reverseTransitionDuration: const Duration(milliseconds: 560),
        pageBuilder: (context, animation, _) =>
            MapPage(open: open, window: window, arrival: animation, onChoose: onChoose),
      );
}

/// The map of the campus, two to three times as large as the scene on the tab.
/// It can be dragged and pinched. A tap on a place opens its panel, and from
/// there somebody can be sent to walk to it.
class MapPage extends StatefulWidget {
  const MapPage({super.key, this.open, this.window, this.arrival, this.onChoose});

  /// Place to open first.
  final String? open;

  /// The scene to grow out of while [arrival] runs.
  final MapWindow Function()? window;
  final Animation<double>? arrival;

  /// Called with the id of the place that was opened, or null when it was
  /// closed.
  final ValueChanged<String?>? onChoose;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with TickerProviderStateMixin {
  late final _springs = PlaceSprings(this);
  late final _mover = CameraMover(this)..addListener(_look);
  late final _stroll = AnimationController(vsync: this)..addListener(_step);
  late final _arrival = widget.arrival ?? kAlwaysCompleteAnimation;

  /// 0 the scene on the tab, 1 the whole screen.
  late final _grown = CurvedAnimation(
    parent: _arrival,
    curve: const Interval(.1, 1, curve: Cubic(.42, 0, .14, 1)),
    reverseCurve: const Interval(.12, 1, curve: Curves.easeInOutCubic),
  );

  /// The picture is the same at first, so only words and buttons fade.
  late final _shown = CurvedAnimation(parent: _arrival, curve: const Interval(0, .13));

  /// The panel springs up by itself and only leaves with the page.
  late final _panel = CurvedAnimation(
    parent: _arrival,
    curve: const Threshold(0),
    reverseCurve: const Interval(.4, 1, curve: Curves.easeIn),
  );
  final _camera = ValueNotifier(const Camera(Offset.zero, 1));
  final _walk = ValueNotifier<Walk?>(null);
  Track? _track;
  String? _chosen;
  Timer? _greet;
  bool _ready = false;

  /// Where the last walk ended. Whoever has not walked yet starts at the gate.
  static String? _ended;
  String get _here => _ended ?? 'gate';

  @override
  void initState() {
    super.initState();
    _arrival.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mover.size = MediaQuery.sizeOf(context);
    if (_ready) return;
    _ready = true;
    final open = widget.open;
    final known = open != null && University.places.any((p) => p.id == open);
    _mover.place(const Offset(4, 138), 1.5);
    if (!known) {
      _look();
      return;
    }
    if (widget.window != null) {
      // The flag is already up in the scene on the tab, so it is up here too.
      final (eye, zoom) = _view(open);
      _mover.place(eye, zoom);
      _springs.choose(open, calm: true);
    }
    // The land moves first, then the panel comes up.
    _greet = Timer(context.motion(const Duration(milliseconds: 150)), () => _choose(open));
    _look();
  }

  @override
  void dispose() {
    _greet?.cancel();
    _arrival.removeListener(_look);
    for (final c in [_grown, _shown, _panel]) {
      c.dispose();
    }
    _springs.dispose();
    _mover.dispose();
    _stroll.dispose();
    _camera.dispose();
    _walk.dispose();
    super.dispose();
  }

  /// Where the page grows out of. Null once it is there, or when it just
  /// appears.
  MapWindow? get _window => _grown.value == 1 || context.calm ? null : widget.window?.call();

  void _look() => _camera.value = switch (_window) {
    null => _mover.camera,
    (:final view, rect: _) => Camera.between(view, _mover.camera, _grown.value),
  };

  /// Where to look from so that a place sits above the panel.
  (Offset, double) _view(String id) {
    final zoom = math.max(_mover.zoom, 2.3).clamp(2.3, 3.4);
    final r = Layout.outline(id).getBounds();
    return (r.center + Offset(0, _mover.size.height * .19 / zoom), zoom);
  }

  void _choose(String? id) {
    if (id == _chosen) return;
    _endWalk();
    if (id != null) Buzz.tap(context);
    _springs.choose(id, calm: context.calm);
    setState(() => _chosen = id);
    widget.onChoose?.call(id);
    if (id == null) return;
    final (eye, zoom) = _view(id);
    _mover.flyTo(eye, zoom, calm: context.calm);
  }

  /// Where the round buttons lie over the map.
  List<Rect> get _buttons {
    final top = MediaQuery.paddingOf(context).top + 6;
    return [Rect.fromLTWH(14, top, 44, 44), Rect.fromLTWH(_mover.size.width - 110, top, 96, 44)];
  }

  void _tap(Offset at) {
    if (flagHit(at, _mover.size, _camera.value, _springs, covered: _buttons)) return;
    _choose(CampusView.placeAt(at, _camera.value));
  }

  void _endWalk() {
    _stroll.stop();
    _track = null;
    _walk.value = null;
  }

  void _setOff() {
    final to = _chosen;
    // The panel is already closing, so no place is chosen.
    if (to == null) return;
    final track = Track(Layout.way(_here, to));
    setState(() => _track = track);
    // Step back far enough to see the whole way.
    var box = Rect.fromPoints(
      Layout.outline(_here).getBounds().center,
      Layout.outline(to).getBounds().center,
    ).inflate(34);
    for (final p in track.points) {
      box = box.expandToInclude(
        Rect.fromCircle(center: Offset(p.dx - p.dy, (p.dx + p.dy) / 2), radius: 26),
      );
    }
    final size = _mover.size;
    final zoom = math.min(size.width / box.width, size.height * .5 / box.height).clamp(.9, 2.4);
    _mover.flyTo(box.center + Offset(0, size.height * .19 / zoom), zoom, calm: context.calm);
    if (context.calm) {
      _walk.value = (track: track, drawn: 1, done: 1, wear: context.hues.bloom);
      setState(() => _ended = to);
      return;
    }
    _stroll
      ..duration = Duration(milliseconds: 1300 + (track.length * 13).round())
      ..forward(from: 0).whenComplete(() {
        if (!mounted || _track != track || !_stroll.isCompleted) return;
        Buzz.thud(context);
        _springs.nudge(to, 1);
        setState(() => _ended = to);
        final (eye, zoom) = _view(to);
        _mover.flyTo(eye, zoom, calm: context.calm);
      });
  }

  void _step() {
    final track = _track;
    if (track == null) return;
    final ms = _stroll.value * _stroll.duration!.inMilliseconds;
    _walk.value = (
      track: track,
      drawn: Curves.easeInOut.transform((ms / 900).clamp(0, 1)),
      done: Curves.easeInOutSine.transform(
        ((ms - 900) / (_stroll.duration!.inMilliseconds - 900)).clamp(0, 1),
      ),
      wear: context.hues.bloom,
    );
  }

  @override
  Widget build(BuildContext context) {
    final life = CampusLife.of(context);
    final h = context.hues;
    final dim = h.dark ? .22 : 0.0;
    final tone = SkyTone.at(life.hour, dim: dim);
    final top = MediaQuery.paddingOf(context).top;
    Widget round(IconData icon, String label, VoidCallback onTap) =>
        RoundButton(icon, label: label, onTap: onTap, fill: h.paper, ink: h.ink);
    final land = Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _grown,
          child: Sky(hour: life.hour, dim: dim, sun: life.sunOrMoon, horizon: .52, peak: .08),
          // The same sky as on the tab, drawn out to the size of the screen.
          builder: (context, sky) => switch (_window) {
            null => sky!,
            (:final rect, view: _) => Stack(
              children: [
                Positioned.fromRect(
                  rect: Rect.lerp(rect, Offset.zero & _mover.size, _grown.value)!,
                  child: sky!,
                ),
              ],
            ),
          },
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onScaleStart: (_) => _mover.grab(),
          onScaleUpdate: (d) {
            _mover.drag(d.localFocalPoint, d.focalPointDelta, d.scale / _spread);
            _spread = d.scale;
          },
          onScaleEnd: (d) {
            _spread = 1;
            _mover.release(d.velocity.pixelsPerSecond);
          },
          onTapUp: (d) => _tap(d.localPosition),
          onDoubleTapDown: (d) => _twice = d.localPosition,
          onDoubleTap: () => _mover.step(_twice, calm: context.calm),
          child: CampusView(
            life: life,
            camera: _camera,
            springs: _springs,
            walk: _walk,
            names: true,
            covered: _buttons,
            onOpen: _choose,
          ),
        ),
      ],
    );
    return AnnotatedRegion(
      value: overlayFor(onDark: tone.darkSky),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FadeTransition(
              opacity: _shown,
              child: AnimatedBuilder(
                animation: _grown,
                child: land,
                builder: (context, land) {
                  final window = _window;
                  return ClipPath(
                    clipper: window == null ? null : _LandClipper(window.rect, _grown.value),
                    clipBehavior: window == null ? Clip.none : Clip.antiAlias,
                    child: land,
                  );
                },
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              top: top + 6,
              child: FadeTransition(
                opacity: _shown,
                child: Row(
                  children: [
                    round(Icons.arrow_back_rounded, 'Back', () => Navigator.of(context).maybePop()),
                    const Spacer(),
                    round(Icons.search_rounded, 'Search', () => context.push(const SearchPage())),
                    const SizedBox(width: 8),
                    round(Icons.zoom_out_map_rounded, 'See all of it', () {
                      _choose(null);
                      _mover.flyTo(
                        const Offset(24, 140),
                        _mover.size.width / 500,
                        calm: context.calm,
                      );
                    }),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 1.15), end: Offset.zero).animate(_panel),
                child: PlacePanel(
                  place: _chosen == null ? null : University.place(_chosen!),
                  from: University.place(_here),
                  walked: _ended != null,
                  walk: _walk,
                  onWalk: _setOff,
                  onClose: () => _choose(null),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _spread = 1;
  Offset _twice = Offset.zero;
}

/// The land as far as it has grown: from the [scene] on the tab down to the
/// foot of the screen. Its edge is the lawn that ends every scene.
class _LandClipper extends CustomClipper<Path> {
  _LandClipper(this.scene, this.t);
  final Rect scene;
  final double t;

  @override
  Path getClip(Size size) {
    const b = 36.0;
    final w = size.width;
    final y = scene.bottom + 1 + (size.height + b - scene.bottom) * t - b;
    return Path()
      ..moveTo(0, y + b * .5)
      ..cubicTo(w * .18, y + b * .04, w * .38, y + b * .2, w * .55, y + b * .5)
      ..cubicTo(w * .72, y + b * .8, w * .88, y + b * .66, w, y + b * .3)
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
  }

  @override
  bool shouldReclip(_LandClipper old) => old.t != t || old.scene != scene;
}
