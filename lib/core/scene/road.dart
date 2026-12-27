import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/people.dart';
import '../campus/transit.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../motion/ambient.dart';
import '../motion/motion.dart';
import '../ui/buttons.dart';
import 'road_land.dart';
import 'road_painter.dart';
import 'sky.dart';

/// A bus route as a road winding down through the country, seen from a hill.
/// The bus drives along it, stops are shelters with their names, and the sky
/// above is the sky of the hour.
///
/// It knows the route and nothing about who is looking, so a rider, a driver
/// and a guardian can all use it.
class RoadView extends StatefulWidget {
  const RoadView({
    super.key,
    required this.route,
    required this.progress,
    required this.hour,
    this.stop,
    this.onStop,
    this.rider,
    this.inset = const EdgeInsets.only(top: 210),
  });

  final BusRoute route;

  /// How far the bus is along the whole route, 0 to 1, as
  /// [TransitStore.progress] gives it. It is updated in steps; the bus glides.
  final double progress;
  final double hour;

  /// Index of the stop to point out.
  final int? stop;

  /// Called with the index of a stop that was tapped.
  final ValueChanged<int>? onStop;

  /// Someone on board whose face to show above the bus.
  final Person? rider;

  /// Parts covered by other things: a headline over the sky, a sheet below.
  /// The land begins at the top inset.
  final EdgeInsets inset;

  @override
  State<RoadView> createState() => _RoadViewState();
}

class _RoadViewState extends State<RoadView> with SingleTickerProviderStateMixin {
  final _view = RoadSight();
  late final _ticker = createTicker(_tick);
  RoadLand? _land;
  Size _size = Size.zero;
  Duration _before = Duration.zero;

  /// Progress per second while the bus catches up with [RoadView.progress].
  double _pace = 0;

  /// Whether somebody has dragged the view away from the bus, and how fast it
  /// still slides after that, in pixels per second.
  bool _astray = false;
  double _slide = 0;

  /// How long the bus takes to glide to a newly reported place, in seconds. It is
  /// about the time between two reports.
  static const _beat = 3.2;

  @override
  void initState() {
    super.initState();
    _view.at = widget.progress;
  }

  @override
  void didUpdateWidget(RoadView old) {
    super.didUpdateWidget(old);
    if (old.route.id != widget.route.id || widget.progress < _view.at || context.calm) {
      _view.at = widget.progress;
      _pace = 0;
    } else if (old.progress != widget.progress) {
      _pace = (widget.progress - _view.at) / _beat;
    }
    if (old.route.id != widget.route.id || old.stop != widget.stop) _astray = false;
    _wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _land?.dispose();
    _view.dispose();
    super.dispose();
  }

  double get _room => _size.height - widget.inset.vertical;
  double _limit(double y) => y.clamp(0.0, math.max(0.0, _land!.length - _room));

  /// Where to look: at the bus, and at the chosen stop too if both fit.
  double _aim() {
    final bus = _land!.place(_view.at).at.dy;
    final stop = widget.stop == null ? bus : _land!.stops[widget.stop!].dy;
    if (stop <= bus) return _limit(bus - _room * .42);
    return _limit(math.min((bus + stop) / 2 - _room * .5, bus - 62));
  }

  void _wake() {
    // For a new route, build makes the land and decides where to look.
    if (_land?.route.id != widget.route.id) return;
    if (context.calm) {
      _view
        ..at = widget.progress
        ..top = _astray ? _view.top : _aim()
        ..tell();
    } else if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min(.05, (now - _before).inMicroseconds / 1e6);
    _before = now;
    final left = widget.progress - _view.at;
    _view.at = left <= _pace * dt || _pace <= 0 ? widget.progress : _view.at + _pace * dt;
    var still = _view.at == widget.progress;
    if (_astray) {
      _view.top = _limit(_view.top + _slide * dt);
      _slide *= math.exp(-3.4 * dt);
      still = still && _slide.abs() < 6;
    } else {
      final gap = _aim() - _view.top;
      _view.top += gap * (1 - math.exp(-4.5 * dt));
      still = still && gap.abs() < .4;
    }
    _view.tell();
    if (still) _ticker.stop();
  }

  void _push(DragUpdateDetails d) {
    if (!_astray) setState(() => _astray = true);
    _slide = 0;
    _view
      ..top = _limit(_view.top - d.delta.dy)
      ..tell();
  }

  void _follow() {
    setState(() => _astray = false);
    _wake();
  }

  void _tap(TapUpDetails d) {
    final p = d.localPosition - Offset(0, widget.inset.top - _view.top);
    int? best;
    var near = 34.0;
    for (var i = 0; i < _land!.stops.length; i++) {
      final box = _land!
          .sign(i)
          .expandToInclude(Rect.fromCircle(center: _land!.stops[i], radius: 16));
      final gap =
          (Offset(p.dx.clamp(box.left, box.right), p.dy.clamp(box.top, box.bottom)) - p).distance;
      if (gap < near) (best, near) = (i, gap);
    }
    if (best == null) return;
    Buzz.tick(context);
    widget.onStop?.call(best);
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final dim = context.hues.dark ? .22 : 0.0;
    // Ten minutes make no difference to the light.
    final hour = (widget.hour * 6).round() / 6;
    return LayoutBuilder(
      builder: (context, box) {
        final fresh = _land?.route.id != widget.route.id;
        final size = box.biggest;
        if (_land?.route.id != widget.route.id ||
            _land?.width != size.width ||
            _land?.hour != hour ||
            _land?.dim != dim) {
          final old = _land;
          _land = RoadLand(widget.route, size.width, hour, dim);
          if (old != null) SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
        }
        final moved = size != _size;
        _size = size;
        if (fresh || moved && !_ticker.isActive) _view.top = _astray ? _limit(_view.top) : _aim();
        return Stack(
          fit: StackFit.expand,
          children: [
            Sky(hour: hour, dim: dim, sun: false, clouds: 0),
            RepaintBoundary(
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label:
                    '${widget.route.name} route, ${(widget.progress * 100).round()} percent driven',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: widget.onStop == null ? null : _tap,
                  onVerticalDragUpdate: _push,
                  onVerticalDragEnd: (d) {
                    _slide = context.calm ? 0 : -d.velocity.pixelsPerSecond.dy;
                    _wake();
                  },
                  child: CustomPaint(
                    painter: RoadPainter(
                      _land!,
                      _view,
                      time,
                      horizon: widget.inset.top,
                      stop: widget.stop,
                      rider: widget.rider,
                      onStop: widget.onStop,
                    ),
                  ),
                ),
              ),
            ),
            if (_astray)
              Positioned(
                right: 16,
                bottom: widget.inset.bottom + 14,
                child: RoundButton(
                  Icons.directions_bus_rounded,
                  label: 'Back to the bus',
                  onTap: _follow,
                  fill: const Color(0xFFFFF4E2),
                  ink: Hues.slipInk,
                ),
              ),
          ],
        );
      },
    );
  }
}
