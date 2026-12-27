import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';

/// The steel tray at the foot of the menu. Every dish that lands pushes it down
/// and tips it, and it swings back by itself.
class TrayBar extends StatefulWidget {
  const TrayBar({super.key, required this.lines, required this.onTap});

  /// The dishes that have landed: their ids and how many of each.
  final Map<String, int> lines;
  final VoidCallback onTap;

  /// The largest number of wells. The last one counts the dishes beyond that.
  static const most = 6;

  @override
  State<TrayBar> createState() => TrayBarState();
}

/// Public, so that the menu can ask where a dish lands and report the [hit].
class TrayBarState extends State<TrayBar> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_step);
  final _pose = ValueNotifier((dip: 0.0, tilt: 0.0));
  double _dipSpeed = 0, _tiltSpeed = 0;
  Duration _last = Duration.zero;

  double get _height => widget.lines.isEmpty ? 62 : 104;

  @override
  void dispose() {
    _ticker.dispose();
    _pose.dispose();
    super.dispose();
  }

  /// The place on the screen where [dish] lies, or where it will land.
  Rect spotFor(String dish) {
    final box = context.findRenderObject()! as RenderBox;
    final ids = widget.lines.keys.toList();
    final known = ids.indexOf(dish);
    final slot = math.min(known < 0 ? ids.length : known, TrayBar.most - 1);
    final cell = TrayFace._well(
      slot,
      TrayFace._wells(known < 0 ? ids.length + 1 : ids.length),
      box.size,
    );
    final at = box.localToGlobal(cell.center);
    return Rect.fromCenter(
      center: at,
      width: TrayFace._picture(cell),
      height: TrayFace._picture(cell),
    );
  }

  /// Pushes the tray down because a dish has landed. [x] is where, on the screen:
  /// off the middle, the tray tips to that side.
  void hit(double x) {
    if (context.calm) return;
    final box = context.findRenderObject()! as RenderBox;
    final lean = ((x - box.localToGlobal(Offset.zero).dx) / box.size.width * 2 - 1).clamp(
      -1.0,
      1.0,
    );
    _dipSpeed += 190;
    _tiltSpeed += lean * 1.15;
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _step(Duration at) {
    final dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .032);
    _last = at;
    final (:dip, :tilt) = _pose.value;
    _dipSpeed += (-dip * 430 - _dipSpeed * 15) * dt;
    _tiltSpeed += (-tilt * 380 - _tiltSpeed * 9) * dt;
    _pose.value = (dip: dip + _dipSpeed * dt, tilt: tilt + _tiltSpeed * dt);
    if (dip.abs() < .1 && _dipSpeed.abs() < 2 && tilt.abs() < .0006 && _tiltSpeed.abs() < .01) {
      _pose.value = (dip: 0, tilt: 0);
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.lines.isEmpty;
    return ValueListenableBuilder(
      valueListenable: _pose,
      builder: (context, pose, child) => Transform.translate(
        offset: Offset(0, pose.dip),
        child: Transform.rotate(angle: pose.tilt, child: child),
      ),
      child: Press(
        onTap: empty ? null : widget.onTap,
        give: .985,
        label: empty
            ? 'Your tray is empty'
            : 'Your tray, ${Fmt.plural(widget.lines.values.fold(0, (a, b) => a + b), 'thing')}',
        hint: empty ? null : 'Change what is on it',
        child: AnimatedContainer(
          duration: context.motion(Moves.brisk),
          curve: Moves.ease,
          height: _height,
          child: TrayFace(widget.lines),
        ),
      ),
    );
  }
}

/// The tray itself: one well for each dish, at least three. An empty tray has a
/// single long well with a line of help in it. With [still], the dishes do not
/// make the little jump of something new.
class TrayFace extends StatelessWidget {
  const TrayFace(this.lines, {super.key, this.still = false});
  final Map<String, int> lines;
  final bool still;

  static int _wells(int dishes) => dishes == 0 ? 1 : dishes.clamp(3, TrayBar.most);

  static Rect _well(int i, int count, Size size) {
    const edge = 9.0, gap = 7.0;
    final w = (size.width - edge * 2 - gap * (count - 1)) / count;
    return Rect.fromLTWH(edge + i * (w + gap), edge, w, size.height - edge * 2);
  }

  static double _picture(Rect well) => (well.width - 4).clamp(20.0, 76.0);

  @override
  Widget build(BuildContext context) {
    final ids = lines.keys.toList();
    final dark = context.hues.dark;
    return LayoutBuilder(
      builder: (context, box) => TweenAnimationBuilder<double>(
        tween: Tween(end: _wells(ids.length).toDouble()),
        duration: context.motion(Moves.brisk),
        curve: Moves.ease,
        builder: (context, n, _) {
          // While the number of wells changes, they slide into their new places.
          final size = box.biggest, a = n.floor(), t = n - a;
          final wells = [
            for (var i = 0; i < n.ceil(); i++)
              t == 0 ? _well(i, a, size) : Rect.lerp(_well(i, a, size), _well(i, a + 1, size), t)!,
          ];
          return CustomPaint(
            painter: SteelTrayPainter([
              for (final w in wells) w.width > 4 ? w : Rect.zero,
            ], dark: dark),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (ids.isEmpty)
                  Center(
                    child: Text(
                      'Tap a dish to put it on the tray',
                      style: T.label.tint(Hues.slipInk),
                    ),
                  ),
                for (final (i, id) in ids.indexed)
                  if (i < wells.length && i < TrayBar.most)
                    Positioned.fromRect(
                      rect: wells[i],
                      child: _Helping(
                        key: ValueKey(id),
                        id: id,
                        count: lines[id]!,
                        size: _picture(wells[i]),
                        still: still,
                        more: i == TrayBar.most - 1 ? ids.length - TrayBar.most : 0,
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A dish in its well, with the number of helpings.
class _Helping extends StatelessWidget {
  const _Helping({
    super.key,
    required this.id,
    required this.count,
    required this.size,
    required this.still,
    required this.more,
  });
  final String id;
  final int count;
  final double size;
  final bool still;

  /// How many dishes have no well of their own. The last well shows this number.
  final int more;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      TweenAnimationBuilder<double>(
        key: ValueKey(count),
        tween: Tween(begin: still || context.calm ? 1 : .82, end: 1),
        duration: const Duration(milliseconds: 460),
        curve: Moves.bouncy,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: FittedBox(child: DishPicture(id, size: size)),
      ),
      if (count > 1 || more > 0)
        Positioned(
          right: -3,
          bottom: -2,
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 4, 7, 3),
            decoration: ShapeDecoration(color: Hues.slipInk, shape: Corners.soft(10)),
            child: Text(
              more > 0 ? '+$more' : '$count',
              style: T.figureSmall.size(13.5).tint(const Color(0xFFFFFFFF)),
            ),
          ),
        ),
    ],
  );
}
