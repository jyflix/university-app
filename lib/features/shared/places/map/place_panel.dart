import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'campus_life.dart';
import 'campus_view.dart';
import 'layout.dart';
import 'place_now.dart';

/// The sheet at the foot of the map: what a place is, what is happening there
/// now, and the walk to it. Drag it down to put it away.
class PlacePanel extends StatefulWidget {
  const PlacePanel({
    super.key,
    required this.place,
    required this.from,
    required this.walked,
    required this.walk,
    required this.onWalk,
    required this.onClose,
  });

  /// Null while no place is open.
  final Place? place;

  /// Where a walk starts, and whether one has ended there.
  final Place from;
  final bool walked;
  final ValueNotifier<Walk?> walk;
  final VoidCallback onWalk;
  final VoidCallback onClose;

  @override
  State<PlacePanel> createState() => _PlacePanelState();
}

class _PlacePanelState extends State<PlacePanel> with SingleTickerProviderStateMixin {
  /// 0 is out of sight, 1 is up.
  late final _c = AnimationController.unbounded(vsync: this);
  final _box = GlobalKey();
  Place? _shown;

  @override
  void didUpdateWidget(PlacePanel old) {
    super.didUpdateWidget(old);
    if (widget.place != null) _shown = widget.place;
    if ((widget.place == null) != (old.place == null)) _spring(widget.place == null ? 0 : 1, 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double get _height => _box.currentContext?.size?.height ?? 300;

  void _spring(double to, double velocity) {
    if (context.calm) {
      _c.value = to;
      return;
    }
    _c.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 320, damping: 31),
        _c.value,
        to,
        velocity,
      ),
    );
  }

  void _drop(DragEndDetails d) {
    final v = -d.velocity.pixelsPerSecond.dy / _height;
    if (v < -1.4 || _c.value < .6) {
      _spring(0, v);
      widget.onClose();
    } else {
      _spring(1, v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final place = _shown;
    if (place == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => _c.value < .005 && widget.place == null
          ? const SizedBox.shrink()
          : FractionalTranslation(translation: Offset(0, 1 - _c.value), child: child),
      child: GestureDetector(
        key: _box,
        onVerticalDragStart: (_) => _c.stop(),
        onVerticalDragUpdate: (d) => _c.value = (_c.value - d.delta.dy / _height).clamp(0, 1.04),
        onVerticalDragEnd: _drop,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: h.ground,
            shape: const RoundedSuperellipseBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.sheet)),
            ),
            shadows: [
              BoxShadow(
                color: const Color(0xFF160E22).withValues(alpha: .22),
                blurRadius: 30,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Ground below the screen, for when the spring overshoots.
              Positioned(
                left: 0,
                right: 0,
                bottom: -60,
                height: 61,
                child: ColoredBox(color: h.ground),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .62),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    Gap.page,
                    10,
                    Gap.page,
                    MediaQuery.paddingOf(context).bottom + 14,
                  ),
                  child: Resize(
                    child: _Now(
                      key: ValueKey(place.id),
                      place: place,
                      from: widget.from,
                      walked: widget.walked,
                      walk: widget.walk,
                      onWalk: widget.onWalk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Now extends StatelessWidget {
  const _Now({
    super.key,
    required this.place,
    required this.from,
    required this.walked,
    required this.walk,
    required this.onWalk,
  });
  final Place place;
  final Place from;
  final bool walked;
  final ValueNotifier<Walk?> walk;
  final VoidCallback onWalk;

  /// The page that belongs to a place, for the people who use it.
  (String, AppLink)? _more(BuildContext context) {
    final role = context.me.role;
    final event = context.campus.board.upcoming
        .where((e) => placeOf(e.place) == place.id)
        .firstOrNull;
    return switch (place.id) {
      'canteen' when role == Role.student => ('Read the menu', const AppLink(LinkKind.order)),
      'canteen' when role == Role.cafeteria => ('Open the rail', const AppLink(LinkKind.order)),
      'library' when role == Role.student || role == Role.librarian => (
        'Find a book',
        const AppLink(LinkKind.loan),
      ),
      'clinic' when role != Role.guardian => (
        role == Role.health ? 'Open the queue' : 'See the doctor',
        const AppLink(LinkKind.visit),
      ),
      'bus' => ('Follow a bus', const AppLink(LinkKind.trip)),
      _ when event != null => ('See the poster', AppLink(LinkKind.event, event.id)),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    CampusLife.of(context);
    context.watch<AdmissionStore>();
    context.watch<JobStore>();
    context.watch<OutageStore>();
    final h = context.hues;
    final now = placeNow(context.campus, place);
    final here = from.id == place.id;
    final minutes = here ? 0 : Layout.minutes(Layout.way(from.id, place.id));
    final more = _more(context);
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    Widget wide(Widget button) => big ? button : Expanded(child: button);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(color: h.line, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(header: true, child: Text(place.name, style: T.title.size(24))),
        const SizedBox(height: 2),
        Text(place.note, style: T.body.tint(h.inkSoft)),
        const SizedBox(height: 16),
        Text(now.line, style: T.heading.size(21).tint(h.bloomText)),
        const SizedBox(height: 2),
        Text(now.below, style: T.body),
        if (now.full case (final share, final words)) ...[
          const SizedBox(height: 12),
          MeterBar(share, label: words),
        ],
        const SizedBox(height: 14),
        ValueListenableBuilder(
          valueListenable: walk,
          builder: (context, going, _) {
            final arrived = here || (going != null && going.done >= 1);
            final left = going == null || going.done == 0
                ? minutes
                : (minutes * (1 - going.done)).ceil();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      arrived ? Icons.place_rounded : Icons.directions_walk_rounded,
                      size: 19,
                      color: h.inkSoft,
                    ),
                    const SizedBox(width: 12),
                    if (arrived)
                      Expanded(
                        child: Text(
                          walked || going != null ? 'Your walk ended here' : 'Walks start here',
                          style: T.body.size(15),
                        ),
                      )
                    else ...[
                      RollingNumber(left, style: T.figureSmall.size(17)),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'min on foot ${going == null ? 'from ${from.name}' : 'to go'}',
                          style: T.body.size(15),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Flex(
                  // Large text gets a line for each button.
                  direction: big ? Axis.vertical : Axis.horizontal,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!arrived)
                      wide(
                        CampusButton(
                          going == null ? 'Walk there' : 'On the way',
                          icon: Icons.directions_walk_rounded,
                          onTap: going == null ? onWalk : null,
                        ),
                      ),
                    if (!arrived && more != null) const SizedBox.square(dimension: 10),
                    if (more case (final label, final link))
                      wide(
                        CampusButton(
                          label,
                          tone: arrived ? Tone.bloom : Tone.quiet,
                          onTap: () => context.openLink(link),
                        ),
                      ),
                  ],
                ),
                if (going == null && !arrived)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'The phone does not track you. A walk starts where the last one ended.',
                      style: T.small.tint(h.inkSoft),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        for (final (icon, text) in now.facts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 19, color: h.inkSoft),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: T.body.size(15))),
              ],
            ),
          ),
      ],
    );
  }
}
