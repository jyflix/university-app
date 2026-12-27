import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../../../core/core.dart';
import '../me/help/alert_strip.dart';
import 'events/poster_strip.dart';
import 'map/campus_life.dart';
import 'map/campus_view.dart';
import 'map/layout.dart';
import 'map/map_page.dart';
import 'map/place_now.dart';
import 'map/place_springs.dart';
import 'notices/notice_sheet.dart';
import 'people/people_page.dart';
import 'people/person_sheet.dart';
import 'search/search_page.dart';

/// The last tab of every role: the campus from a hill, and everything that
/// belongs to everybody. Touch a building and it tells you what is going on
/// inside.
class CampusTab extends StatefulWidget {
  const CampusTab({super.key});

  @override
  State<CampusTab> createState() => _CampusTabState();
}

class _CampusTabState extends State<CampusTab> with TickerProviderStateMixin {
  late final _springs = PlaceSprings(this);
  final _camera = ValueNotifier(const Camera(Offset.zero, 1));
  final _scene = GlobalKey();
  Timer? _hello;
  String? _chosen;

  /// Whether somebody has touched a building since the app started. Until then
  /// the page says that they can.
  static bool _learned = false;

  @override
  void initState() {
    super.initState();
    if (!_learned) _hello = Timer(const Duration(milliseconds: 1100), _ripple);
  }

  @override
  void dispose() {
    _hello?.cancel();
    _springs.dispose();
    _camera.dispose();
    super.dispose();
  }

  /// The buildings hop once from left to right, to show that they are alive.
  void _ripple() {
    final row = [...Layout.order]
      ..sort((a, b) => Layout.top(a.id).dx.compareTo(Layout.top(b.id).dx));
    var i = 0;
    _hello = Timer.periodic(const Duration(milliseconds: 70), (beat) {
      if (_learned || context.calm || i == row.length) return beat.cancel();
      _springs.nudge(row[i++].id, .62);
    });
  }

  void _choose(String? id, {bool again = false}) {
    if (id != null && id == _chosen && again) return _open(id);
    if (id == _chosen) return;
    _learned = true;
    if (id != null) Buzz.tap(context);
    _springs.choose(id, calm: context.calm);
    setState(() => _chosen = id);
  }

  void _tap(Offset at, Size size) {
    if (flagHit(at, size, _camera.value, _springs)) return _open(_chosen);
    _choose(CampusView.placeAt(at, _camera.value), again: true);
  }

  /// The map grows out of the scene, starting from the same view of it. What
  /// was last looked at there stays chosen here.
  void _open(String? id) {
    final page = Navigator.of(context).context;
    late MapWindow last;
    MapWindow window() {
      final scene = _scene.currentContext, over = page.mounted ? page.findRenderObject() : null;
      if (scene == null || !scene.mounted || over == null) return last;
      final box = scene.findRenderObject()! as RenderBox;
      final frame = scene.findAncestorRenderObjectOfType<RenderClipRect>() ?? box;
      return last = (
        rect: frame.localToGlobal(Offset.zero, ancestor: over) & frame.size,
        view: Camera(box.localToGlobal(_camera.value.origin, ancestor: over), _camera.value.zoom),
      );
    }

    Navigator.of(context).push(
      MapRoute(
        open: id,
        window: window,
        onChoose: (id) {
          if (!mounted || id == _chosen) return;
          _springs.choose(id, calm: true);
          setState(() => _chosen = id);
        },
      ),
    );
  }

  /// Fits the campus into the lower half of a scene of [size].
  static Camera _frame(Size size, double topBar) {
    final top = math.max(size.height * .485, topBar + 118);
    final zoom = math.min(size.width / 470, (size.height - 22 - top) / 272);
    return Camera(Offset(size.width / 2 - 22 * zoom, size.height - 22 - 272 * zoom), zoom);
  }

  @override
  Widget build(BuildContext context) {
    final life = CampusLife.of(context);
    final now = context.watchNow();
    final tone = SkyTone.at(life.hour, dim: context.hues.dark ? .22 : 0);
    final chosen = _chosen;
    final all = campusNow(context.campus, life);
    final here = chosen == null ? null : placeNow(context.campus, University.place(chosen));
    final line = here?.line ?? all.line;
    final bar = MediaQuery.paddingOf(context).top + 66;
    return SceneHome(
      title: 'Campus',
      height: 456,
      ink: tone.barInk,
      actions: [SceneAction(Icons.map_rounded, 'Open the map', () => _open(_chosen))],
      scene: LayoutBuilder(
        key: _scene,
        builder: (context, box) {
          final size = box.biggest;
          _camera.value = _frame(size, bar);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) => _tap(d.localPosition, size),
            onHorizontalDragUpdate: (d) {
              final id = CampusView.placeAt(d.localPosition, _camera.value);
              if (id != null) _choose(id);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                Sky(
                  hour: life.hour,
                  dim: context.hues.dark ? .22 : 0,
                  sun: life.sunOrMoon,
                  horizon: .52,
                  peak: .08,
                ),
                CampusView(life: life, camera: _camera, springs: _springs, onOpen: _open),
              ],
            ),
          );
        },
      ),
      headline: SceneTitle(
        line,
        above: chosen == null
            ? '${Fmt.weekday(now)}, ${Fmt.time(now)}'
            : University.place(chosen).name,
        below: here?.below ?? (_learned ? all.below : 'Run a finger over the buildings'),
        ink: tone.inkOver(.8, 1),
        oneLine: true,
      ),
      children: const [
        AlertStrip(),
        SizedBox(height: 6),
        SearchDoor(),
        NoticeStrip(),
        PosterStrip(),
        _Doors(),
      ],
    );
  }
}

/// The rows that lead to everything else on campus.
class _Doors extends StatelessWidget {
  const _Doors();

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final c = context.campus;
    final role = context.me.role;
    final shelf = context.watch<BoardStore>().found.where((f) => !f.returned).length;
    final free = context.select<LibraryStore, int>((l) => l.seatsTotal - l.seatsTaken);
    final bus = placeNow(c, University.place('bus'));
    // Roles with their own page for a desk go there, the others to the place.
    AppLink desk(String kind, String place, Set<Role> own) =>
        own.contains(role) ? AppLink(kind) : AppLink(LinkKind.map, place);
    Widget door(IconData icon, String title, String sub, VoidCallback open, {bool last = false}) =>
        CampusRow(
          leading: SizedBox(width: 34, child: Icon(icon, size: 26, color: h.bloomText)),
          title: title,
          sub: sub,
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: open,
          rule: !last,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Around campus'),
        door(
          Icons.people_alt_rounded,
          'People',
          '${c.people.all.where((p) => mayFind(context.me, p)).length} faces and where to find them',
          () => context.push(const PeoplePage()),
        ),
        door(
          Icons.umbrella_rounded,
          'Lost and found',
          shelf == 0 ? 'The shelf is empty' : '${Fmt.plural(shelf, 'thing')} on the shelf',
          () => context.openLink(const AppLink(LinkKind.found)),
        ),
        door(
          Icons.directions_bus_rounded,
          'Buses',
          bus.line,
          () => context.openLink(const AppLink(LinkKind.trip)),
        ),
        door(
          Icons.local_library_rounded,
          University.library,
          '${Fmt.plural(free, 'seat')} free',
          () => context.openLink(
            desk(LinkKind.loan, 'library', const {Role.student, Role.librarian}),
          ),
        ),
        door(
          Icons.sos_rounded,
          'Get help',
          'Security comes to where you are',
          () => context.openLink(const AppLink(LinkKind.sos)),
        ),
        door(
          Icons.tune_rounded,
          'Settings',
          'Theme, motion and time of day',
          () => context.openLink(const AppLink(LinkKind.settings)),
          last: true,
        ),
      ],
    );
  }
}
