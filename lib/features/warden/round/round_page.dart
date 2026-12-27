import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../core/core.dart';
import '../house/gliding_hour.dart';
import '../house/house_layout.dart';
import '../house/house_look.dart';
import '../house/house_view.dart';
import 'roll_call.dart';
import 'room_sheet.dart';
import 'round_footer.dart';
import 'round_list.dart';

/// The evening round. The house fills the screen, every shutter closed, and
/// each room you touch opens and shows who is in. When all are counted the
/// lights go out floor by floor.
class RoundPage extends StatefulWidget {
  const RoundPage({super.key, required this.from});

  /// The layout of the house on the page below. The house grows from there
  /// until it fills the screen.
  final HouseLayout from;

  static Route<void> route(HouseLayout from, {bool calm = false}) => PageRouteBuilder(
    opaque: false,
    transitionDuration: calm ? Duration.zero : const Duration(milliseconds: 820),
    reverseTransitionDuration: calm ? Duration.zero : const Duration(milliseconds: 460),
    pageBuilder: (_, _, _) => RoundPage(from: from),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(
        parent: a,
        curve: const Interval(0, _there),
        reverseCurve: const Interval(0, .5),
      ),
      child: child,
    ),
  );

  /// The part of the opening animation after which this page covers the one
  /// below completely.
  static const _there = .2;

  @override
  State<RoundPage> createState() => _RoundPageState();
}

class _RoundPageState extends State<RoundPage> {
  HouseMood _mood = HouseMood.open;
  int _floor = 1;
  bool _touched = false;
  ModalRoute<void>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    if (context.calm) _mood = HouseMood.round;
    _route = ModalRoute.of(context)!..animation!.addListener(_begin);
    _begin();
  }

  /// Starts roll call and closes the shutters as soon as this page covers the
  /// one below. Otherwise the numbers down there would be seen to change.
  void _begin() {
    // For its first frame a page is laid out unseen, with its animation at 1.
    if (_route!.offstage || _route!.animation!.value < RoundPage._there) return;
    _route!.animation!.removeListener(_begin);
    afterFrame(this, () {
      RollCall.begin(context.campus);
      setState(() => _mood = HouseMood.round);
    });
  }

  @override
  void dispose() {
    _route?.animation?.removeListener(_begin);
    super.dispose();
  }

  void _knock(RoomSight room) {
    if (_mood != HouseMood.round) return;
    final c = context.campus;
    if (roomChecked(c.hostel, room.people)) return;
    RollCall.knock(c, room);
    if (room.people.any((p) => c.hostel.rollOf(p.id) == false)) Buzz.tap(context);
    setState(() => (_floor = room.floor, _touched = true));
  }

  /// Counts a room, or opens its sheet when it has been counted. [night] is a
  /// context inside the dark theme, so that the sheet is dark as well.
  void _tap(BuildContext night, RoomSight room) {
    if (_mood != HouseMood.round) return;
    if (!roomChecked(context.campus.hostel, room.people)) {
      Buzz.tick(context);
      return _knock(room);
    }
    showCampusSheet<void>(night, title: 'Room ${room.no}', builder: (_) => RoomSheet(room.no));
  }

  /// What the sign above a window says: `304, Dev in, Karan not in`.
  String _tag(RoomSight s) {
    final hostel = context.campus.hostel;
    final here = [
      for (final p in s.people)
        if (hostel.rollOf(p.id) ?? false) p,
    ];
    final gone = [
      for (final p in s.people)
        if (hostel.rollOf(p.id) == false) p,
    ];
    final out = [
      for (final p in s.people)
        if (hostel.presenceOf(p.id) == Presence.out) p,
    ];
    return '${s.no}, ${[if (here.isNotEmpty) '${namesOf(here)} in', if (gone.isNotEmpty) '${namesOf(gone)} not in', if (out.isNotEmpty) '${namesOf(out)} excused'].join(', ')}';
  }

  void _close() {
    Buzz.thud(context);
    context.campus.hostel.closeRoll();
    setState(() => _mood = HouseMood.asleep);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    context.watch<HostelStore>();
    context.watch<OutpassStore>();
    context.watchNow();
    final roll = RollCall(c);
    final asleep = _mood == HouseMood.asleep;
    final route = ModalRoute.of(context)!.animation!;
    // The round is made in the dark, whatever the theme of the phone.
    return Theme(
      data: campusTheme(Role.warden, Brightness.dark),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(onDark: true),
        child: Builder(
          builder: (context) {
            final media = MediaQuery.of(context);
            final headline = _Headline(roll, asleep: asleep, touched: _touched);
            final clear = SceneTitle.topOf(context) + _Headline.heightIn(context);
            final full = HouseLayout(
              media.size,
              top: clear + 10 + HouseLayout.roof,
              ground:
                  media.size.height - math.max(14, media.padding.bottom) - RoundFooter.plain - 34,
            );
            return AnimatedBuilder(
              animation: route,
              child: GlidingHour(
                c.clock.hour,
                builder: (hour) => AnimatedBuilder(
                  animation: route,
                  builder: (_, _) {
                    // The lawn runs down to the edge of the screen from the start, only
                    // the house grows.
                    final grown = HouseLayout.lerp(
                      widget.from,
                      full,
                      Moves.inOut.transform(route.value.clamp(0, 1)),
                    );
                    final layout = HouseLayout(media.size, top: grown.top, ground: grown.ground);
                    return HouseView(
                      layout: layout,
                      hour: hour,
                      mood: _mood,
                      anyWay: true,
                      warden: context.me,
                      floor: _mood == HouseMood.round ? _floor : 0,
                      tag: _mood == HouseMood.round ? _tag : null,
                      onSweep: _knock,
                      onTap: (room) => _tap(context, room),
                      label:
                          '${University.hostel} at roll call. ${roll.counted} of ${roll.total} counted. The button at the top opens it as a list.',
                    );
                  },
                ),
              ),
              builder: (context, house) {
                final late = Curves.easeOut.transform(((route.value - .55) / .45).clamp(0, 1));
                return Material(
                  type: MaterialType.transparency,
                  child: Stack(
                    children: [
                      Positioned.fill(child: house!),
                      if (asleep) Positioned.fill(child: _Flowers(c.clock.now)),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        top: SceneTitle.topOf(context),
                        child: IgnorePointer(
                          child: Opacity(opacity: late, child: headline),
                        ),
                      ),
                      Positioned(
                        left: Gap.page - 6,
                        right: Gap.page - 6,
                        top: media.padding.top + 8,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            RoundButton(
                              Icons.arrow_back_rounded,
                              label: 'Back',
                              onTap: () => Navigator.of(context).maybePop(),
                              fill: const Color(0x29FFFFFF),
                              ink: Colors.white,
                            ),
                            if (!asleep)
                              RoundButton(
                                Icons.format_list_bulleted_rounded,
                                label: 'As a list',
                                onTap: () => context.push(const RoundList()),
                                fill: const Color(0x29FFFFFF),
                                ink: Colors.white,
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        bottom: math.max(14, media.padding.bottom),
                        child: Transform.translate(
                          offset: Offset(0, 60 * (1 - late)),
                          child: Opacity(
                            opacity: late,
                            child: RoundFooter(roll, asleep: asleep, onClose: _close),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// The headline with the number of people counted, which rolls up as shutters
/// open.
class _Headline extends StatelessWidget {
  const _Headline(this.roll, {required this.asleep, required this.touched});
  final RollCall roll;
  final bool asleep;
  final bool touched;

  static const _grow = 1.15;

  static double heightIn(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _grow).scale(76);

  String get _below {
    if (asleep) {
      return [
        '${roll.here} in their rooms',
        if (roll.excused.isNotEmpty) '${roll.excused.length} out on a pass',
        if (roll.missing.isNotEmpty) '${roll.missing.length} not in',
      ].join(', ');
    }
    if (roll.done) {
      return roll.missing.isEmpty
          ? 'Everyone is in'
          : '${namesOf(roll.missing)} ${roll.missing.length == 1 ? 'is' : 'are'} not in';
    }
    if (!touched) return 'Sweep across the windows, or tap one';
    return roll.missing.isEmpty
        ? '${roll.excused.length} excused with a pass'
        : 'Not in: ${namesOf(roll.missing)}';
  }

  @override
  Widget build(BuildContext context) {
    final big = T.hero.tint(Colors.white);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _grow,
      child: Semantics(
        header: true,
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Swap(
              child: asleep
                  ? StretchText('Good night', key: const ValueKey('night'), style: big)
                  : Row(
                      key: const ValueKey('count'),
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        RollingNumber(
                          roll.counted,
                          style: T.figureLarge.size(48).tint(Colors.white),
                          duration: const Duration(milliseconds: 420),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            'of ${roll.total} counted',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title.size(23).tint(Colors.white),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 5),
            Swap(
              up: 8,
              child: Text(
                _below,
                key: ValueKey(_below),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.body.size(16).weight(520).tint(Colors.white.withValues(alpha: .88)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The parijat flowers that fall over the house after roll call.
class _Flowers extends StatelessWidget {
  const _Flowers(this.seed);
  final DateTime seed;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 2600)),
    builder: (_, t, child) => Opacity(opacity: t, child: child),
    child: PetalDrift(flower: RoleLook.of(Role.warden).flower, count: 11, size: 17, seed: seed.day),
  );
}
