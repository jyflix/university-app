import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';
import 'campus_view.dart';

/// Moves the camera over the map. A finger drags it one to one, letting go
/// keeps the speed, and it can be sent to look at something.
class CameraMover extends ChangeNotifier {
  CameraMover(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;

  /// The point of the drawing that is in the middle of the screen.
  Offset _eye = const Offset(10, 140);
  double _zoom = 1.6;
  Offset _speed = Offset.zero;
  double _zoomSpeed = 0;
  ({Offset eye, double zoom})? _goal;
  Duration _last = Duration.zero;
  Size size = Size.zero;

  static const _land = Rect.fromLTRB(-235, 8, 300, 300);
  static const nearest = 5.0;
  double get _farthest => math.max(.62, size.width / 620);

  double get zoom => _zoom;
  Camera get camera => Camera(size.center(Offset.zero) - _eye * _zoom, _zoom);

  Offset _kept(Offset eye) =>
      Offset(eye.dx.clamp(_land.left, _land.right), eye.dy.clamp(_land.top, _land.bottom));

  /// Puts the camera somewhere without moving there.
  void place(Offset eye, double zoom) {
    _goal = null;
    _speed = Offset.zero;
    _eye = _kept(eye);
    _zoom = zoom;
    notifyListeners();
  }

  void grab() {
    _goal = null;
    _speed = Offset.zero;
    _ticker.stop();
  }

  /// Follows the fingers as they move by [delta] and spread by [scale]. What is
  /// at [focus] stays under them.
  void drag(Offset focus, Offset delta, double scale) {
    final under = camera.toWorld(focus - delta);
    _zoom = (_zoom * scale).clamp(_farthest * .85, nearest * 1.15);
    var eye = under + (size.center(Offset.zero) - focus) / _zoom;
    final kept = _kept(eye);
    // Past the edge of the land it follows only part of the way.
    if (kept != eye) eye = kept + (eye - kept) * .55;
    _eye = eye;
    notifyListeners();
  }

  void release(Offset velocity) {
    _speed = -velocity / _zoom;
    _wake();
  }

  void flyTo(Offset eye, double zoom, {required bool calm}) {
    final to = (eye: _kept(eye), zoom: zoom.clamp(_farthest, nearest));
    if (calm) return place(to.eye, to.zoom);
    _goal = to;
    _wake();
  }

  /// Goes about twice as near at [focus], or back out when it is close already.
  void step(Offset focus, {required bool calm}) {
    final to = _zoom > 3.2 ? 1.6 : _zoom * 1.9;
    final under = camera.toWorld(focus);
    flyTo(under + (size.center(Offset.zero) - focus) / to, to, calm: calm);
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration at) {
    final dt = ((at - _last).inMicroseconds / 1e6).clamp(0.0, .032);
    _last = at;
    if (dt == 0) return;
    if (_goal case final goal?) {
      // Critically damped, so a new goal bends the flight instead of jerking it.
      const k = 46.0;
      final c = 2 * math.sqrt(k);
      _speed += ((goal.eye - _eye) * k - _speed * c) * dt;
      _zoomSpeed += ((goal.zoom - _zoom) * k - _zoomSpeed * c) * dt;
      _eye += _speed * dt;
      _zoom += _zoomSpeed * dt;
      if ((goal.eye - _eye).distance * _zoom < .3 && (goal.zoom - _zoom).abs() < .002) {
        _goal = null;
        _speed = Offset.zero;
        _zoomSpeed = 0;
        _ticker.stop();
      }
    } else {
      final back = _kept(_eye) - _eye;
      final target = _zoom.clamp(_farthest, nearest);
      _speed *= math.exp(-(back == Offset.zero ? 3.4 : 14) * dt);
      _eye += _speed * dt + back * (1 - math.exp(-11 * dt));
      _zoom += (target - _zoom) * (1 - math.exp(-11 * dt));
      if (_speed.distance * _zoom < 4 &&
          back.distance * _zoom < .4 &&
          (target - _zoom).abs() < .002) {
        _ticker.stop();
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
