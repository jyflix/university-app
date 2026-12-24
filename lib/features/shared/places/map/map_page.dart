import 'dart:math' as math;

import '../../../../core/core.dart';
import '../search/search_page.dart';
import 'camera_mover.dart';
import 'campus_life.dart';
import 'campus_view.dart';
import 'layout.dart';
import 'place_panel.dart';
import 'place_springs.dart';

/// Opens the map out of the scene on the Campus tab: it starts from exactly
/// the same view and flies in from there.
class MapRoute extends PageRouteBuilder<void> {
  MapRoute({String? open, required Camera from})
      : super(
          settings: RouteSettings(name: '${AppLink(LinkKind.map, open)}'),
          transitionDuration: const Duration(milliseconds: 760),
          reverseTransitionDuration: const Duration(milliseconds: 460),
          pageBuilder: (context, animation, _) => MapPage(open: open, from: from, arrival: animation),
          transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: CurvedAnimation(parent: animation, curve: const Interval(0, .3), reverseCurve: const Interval(0, .55)), child: child),
        );
}

/// The campus at two to three times the size of the scene. Drag, pinch, tap a
/// place, walk there.
class MapPage extends StatefulWidget {
  const MapPage({super.key, this.open, this.from, this.arrival});

  /// Place to open first.
  final String? open;

  /// The view to fly in from while [arrival] runs.
  final Camera? from;
  final Animation<double>? arrival;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with TickerProviderStateMixin {
  late final _springs = PlaceSprings(this);
  late final _mover = CameraMover(this)..addListener(_look);
  late final _stroll = AnimationController(vsync: this)..addListener(_step);
  final _camera = ValueNotifier(const Camera(Offset.zero, 1));
  final _walk = ValueNotifier<Walk?>(null);
  Track? _track;
  String? _chosen;
  bool _ready = false;

  /// Where the last walk ended. The campus is entered by the gate.
  static String _here = 'gate';

  @override
  void initState() {
    super.initState();
    widget.arrival?.addListener(_look);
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
    if (widget.from != null) {
      final to = _view(open);
      _mover.place(to.$1, to.$2);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _choose(open);
    });
    _look();
  }

  @override
  void dispose() {
    widget.arrival?.removeListener(_look);
    _springs.dispose();
    _mover.dispose();
    _stroll.dispose();
    _camera.dispose();
    _walk.dispose();
    super.dispose();
  }

  void _look() {
    final t = widget.arrival?.value ?? 1;
    final from = widget.from;
    _camera.value = from == null || t == 1 ? _mover.camera : Camera.lerp(from, _mover.camera, Moves.inOut.transform(t));
  }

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
    if (id == null) return;
    final (eye, zoom) = _view(id);
    _mover.flyTo(eye, zoom, calm: context.calm);
  }

  void _tap(Offset at) {
    if (flagHit(at, _mover.size, _camera.value, _springs)) return;
    _choose(CampusView.placeAt(at, _camera.value));
  }

  void _endWalk() {
    _stroll.stop();
    _track = null;
    _walk.value = null;
  }

  void _setOff() {
    final to = _chosen!;
    final track = Track(Layout.way(_here, to));
    setState(() => _track = track);
    // Step back far enough to see the whole way.
    var box = Rect.fromPoints(Layout.outline(_here).getBounds().center, Layout.outline(to).getBounds().center).inflate(34);
    for (final p in track.points) {
      box = box.expandToInclude(Rect.fromCircle(center: Offset(p.dx - p.dy, (p.dx + p.dy) / 2), radius: 26));
    }
    final size = _mover.size;
    final zoom = math.min(size.width / box.width, size.height * .5 / box.height).clamp(.9, 2.4);
    _mover.flyTo(box.center + Offset(0, size.height * .19 / zoom), zoom, calm: context.calm);
    if (context.calm) {
      _walk.value = (track: track, drawn: 1, done: 1, wear: context.hues.bloom);
      setState(() => _here = to);
      return;
    }
    _stroll
      ..duration = Duration(milliseconds: 1300 + (track.length * 13).round())
      ..forward(from: 0).whenComplete(() {
        if (!mounted || _track != track || !_stroll.isCompleted) return;
        Buzz.thud(context);
        _springs.nudge(to, 1);
        setState(() => _here = to);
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
      done: Curves.easeInOutSine.transform(((ms - 900) / (_stroll.duration!.inMilliseconds - 900)).clamp(0, 1)),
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
    Widget round(IconData icon, String label, VoidCallback onTap) => RoundButton(icon, label: label, onTap: onTap, fill: h.paper, ink: h.ink);
    return AnnotatedRegion(
      value: overlayFor(onDark: tone.darkSky),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(fit: StackFit.expand, children: [
          Sky(hour: life.hour, dim: dim, horizon: .5, peak: .1),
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
            child: CampusView(life: life, camera: _camera, springs: _springs, walk: _walk, names: true, onOpen: _choose),
          ),
          Positioned(
            left: 14,
            right: 14,
            top: top + 6,
            child: Row(children: [
              round(Icons.arrow_back_rounded, 'Back', () => Navigator.of(context).maybePop()),
              const Spacer(),
              round(Icons.search_rounded, 'Search', () => context.push(const SearchPage())),
              const SizedBox(width: 8),
              round(Icons.zoom_out_map_rounded, 'See all of it', () {
                _choose(null);
                _mover.flyTo(const Offset(24, 140), _mover.size.width / 500, calm: context.calm);
              }),
            ]),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PlacePanel(
              place: _chosen == null ? null : University.place(_chosen!),
              from: University.place(_here),
              walk: _walk,
              onWalk: _setOff,
              onClose: () => _choose(null),
            ),
          ),
        ]),
      ),
    );
  }

  double _spread = 1;
  Offset _twice = Offset.zero;
}
