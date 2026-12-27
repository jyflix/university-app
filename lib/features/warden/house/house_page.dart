import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/me/help/alert_strip.dart';
import '../rooms/residents_page.dart';
import '../rooms/room_page.dart';
import '../round/roll_call.dart';
import '../round/round_page.dart';
import 'gliding_hour.dart';
import 'house_layout.dart';
import 'house_lists.dart';
import 'house_look.dart';
import 'house_view.dart';

/// The warden's first page: the house as it looks from the garden right now,
/// then who is late, who is out and what waits for a decision.
class HousePage extends StatefulWidget {
  const HousePage({super.key});

  @override
  State<HousePage> createState() => _HousePageState();
}

class _HousePageState extends State<HousePage> with SingleTickerProviderStateMixin {
  static const _height = 470.0;

  late final _lean = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    reverseDuration: const Duration(milliseconds: 420),
  );

  /// How visible the list below the house is. It fades while the camera goes up
  /// to a window.
  late final _list = _lean.drive(
    Tween(
      begin: 1.0,
      end: 0.0,
    ).chain(CurveTween(curve: const Interval(0, .6, curve: Curves.easeOut))),
  );
  final _scroll = PageScroll();
  RoomSight? _peek;
  int _waved = 0;

  /// Whether the windows have been read with a finger since the app started.
  static bool _swept = false;

  @override
  void dispose() {
    _lean.dispose();
    _scroll.dispose();
    super.dispose();
  }

  HouseLayout _layout(BuildContext context, Widget headline) {
    final height = SceneHome.heightOf(context, height: _height, headline: headline);
    final ground = height - 38;
    final clear = SceneTitle.clearOf(context, headline);
    return HouseLayout(
      Size(MediaQuery.sizeOf(context).width, height),
      top: math.min(clear + 9 + HouseLayout.roof, ground - 98),
      ground: ground,
    );
  }

  /// Opens the page of a room: its shutters swing open, the camera goes up to
  /// the window, and the page fades in.
  Future<void> _open(RoomSight room) async {
    if (_peek != null) return;
    Buzz.tap(context);
    if (context.calm) return context.push(RoomPage(room.no));
    setState(() => _peek = room);
    // The room appears while the camera is still on its way in, so the picture
    // never stands still in between.
    await _lean.animateTo(.74).orCancel.catchError((_) {});
    if (!mounted) return;
    unawaited(Navigator.of(context).push(RoomPage.route(room.no)).then((_) => _back()));
    unawaited(_lean.forward().orCancel.catchError((_) {}));
  }

  Future<void> _back() async {
    if (!mounted) return;
    await _lean.reverse().orCancel.catchError((_) {});
    if (mounted) setState(() => _peek = null);
  }

  Future<void> _round(HouseLayout from) async {
    if (_scroll.hasClients && _scroll.offset != 0) {
      context.calm
          ? _scroll.jumpTo(0)
          : await _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
            );
    }
    if (mounted) unawaited(Navigator.of(context).push(RoundPage.route(from, calm: context.calm)));
  }

  Future<void> _word(BuildContext sheet) async {
    final sent = await openWord(sheet);
    if (sent == true && mounted) {
      if (_scroll.hasClients && !context.calm) {
        unawaited(
          _scroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOut),
        );
      }
      setState(() => _waved++);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<HostelStore>();
    final now = context.watchNow();
    final passes = context.watch<OutpassStore>();
    final jobs = context.watch<JobStore>();
    final hour = context.campus.clock.hour;
    final c = context.campus;
    final night = RollCall.eveningAt(hour), closed = RollCall.closedTonight(c);
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final roll = RollCall(c);
    final headline = SceneTitle(
      _line(c, roll, closed),
      above: '${Fmt.greeting(now.hour + now.minute / 60)}, ${context.me.first}',
      below: closed ? _counted(roll) : _waiting(passes, jobs, c.hostel.toHouse.length),
      ink: tone.ink,
      size: MediaQuery.sizeOf(context).height < 720 ? 28 : 34,
    );
    final layout = _layout(context, headline);
    return SceneHome(
      title: 'House',
      height: _height,
      ink: tone.barInk,
      controller: _scroll,
      // The windows are small. This finds a room by its number or a name.
      actions: [
        SceneAction(
          Icons.person_search_rounded,
          'Find a room or a name',
          () => context.push(const ResidentsPage()),
        ),
      ],
      headline: SceneHeadline(
        like: headline,
        child: AnimatedBuilder(
          animation: _lean,
          builder: (_, child) =>
              Opacity(opacity: (1 - _lean.value * 2.4).clamp(0, 1), child: child),
          child: headline,
        ),
      ),
      scene: ClipRect(
        child: AnimatedBuilder(
          animation: _lean,
          builder: (_, child) => Transform(transform: _camera(layout), child: child),
          child: GlidingHour(
            hour,
            builder: (hour) => HouseView(
              layout: layout,
              hour: hour,
              mood: closed && night ? HouseMood.asleep : HouseMood.open,
              peek: _peek?.no,
              lean: _lean,
              waved: _waved,
              tag: (s) => '${s.no}, ${namesOf(s.people)}',
              hint: _swept ? null : '206',
              onSweep: (_) => _swept = true,
              onTap: _open,
              label:
                  '${University.hostel}. ${headline.line}. ${headline.below ?? ''} Every room is listed under Residents.',
            ),
          ),
        ),
      ),
      children: [
        for (final part in [
          const AlertStrip(),
          const OutageLine('kaveri'),
          RollStrip(roll, closed: closed, night: night, onStart: () => _round(layout)),
          const LateSlips(),
          const DeskPile(),
          const OutList(),
          HousePads(onWord: _word),
          const HouseWords(),
          const ResidentsRow(),
        ])
          FadeTransition(opacity: _list, child: part),
      ],
    );
  }

  Matrix4 _camera(HouseLayout l) {
    final room = _peek;
    if (room == null || _lean.value == 0) return Matrix4.identity();
    final t = Curves.easeInCubic.transform(_lean.value);
    final w = l.window(room.floor, room.index);
    final k = 1 + (l.size.width / w.width * .76 - 1) * t;
    final goal = Offset(l.size.width / 2, l.size.height * .68);
    final at = Offset.lerp(w.center, goal, t)!;
    return Matrix4.identity()
      ..translateByDouble(at.dx, at.dy, 0, 1)
      ..scaleByDouble(k, k, 1, 1)
      ..translateByDouble(-w.center.dx, -w.center.dy, 0, 1);
  }

  static String _line(Campus c, RollCall roll, bool closed) {
    if (closed) return 'The house is asleep';
    if (roll.begun && c.hostel.rollOpen) return '${roll.counted} of ${roll.total} counted';
    return '${c.hostel.countOf(Presence.room)} of ${c.hostel.residents.length} are in';
  }

  static String _counted(RollCall r) => [
    '${r.here} in their rooms',
    if (r.excused.isNotEmpty) '${r.excused.length} out on a pass',
    if (r.missing.isNotEmpty) '${r.missing.length} not in',
  ].join(', ');

  static String _waiting(OutpassStore passes, JobStore jobs, int moves) {
    final late = passes.late.length,
        stamp = passes.toStamp.length,
        give = jobs.withStatus(JobStatus.raised).length;
    final parts = [
      if (late > 0) '$late late',
      if (stamp > 0) Fmt.plural(stamp, 'slip'),
      if (give > 0) Fmt.plural(give, 'repair'),
      if (moves > 0) Fmt.plural(moves, 'move'),
    ];
    return parts.isEmpty ? 'Nothing waits for you' : '${parts.join(', ')} for you';
  }
}
