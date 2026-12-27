import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The physics of a card on a strap: a chain of points hanging from the top
/// edge of the screen, with the card as a heavy rod at its end. A finger can
/// hold the card anywhere. The card also turns about its own long axis, on a
/// spring, so it can be flipped.
class Lanyard extends ChangeNotifier {
  static const links = 9;
  static const _dt = 1 / 120;
  static const _gravity = 4200.0;

  /// How much further than its length the strap stretches before the clip
  /// lets go.
  static const breaking = 118.0;

  /// Chain points from the anchor down to the clip, then the foot of the card.
  final _now = List.filled(links + 2, Offset.zero);
  final _before = List.filled(links + 2, Offset.zero);

  Offset _anchor = Offset.zero;
  double _strap = 100;
  double _rod = 100;

  /// Where the finger is, and which part of the card it holds: distance along
  /// the card and to the side of its middle.
  Offset? _finger;
  double _along = 0;
  double _aside = 0;

  double _yaw = 0;
  double _yawSpeed = 0;
  int _half = 0;
  double _left = 0;
  int _still = 0;

  Offset get clip => _now[links];
  Offset get _foot => _now[links + 1];
  bool get held => _finger != null;

  /// Whether the card has come to rest, so that the ticker may stop.
  bool get resting => !held && _still > 40;

  /// Tilt of the card in radians, 0 when it hangs straight.
  double get lean {
    final d = _foot - clip;
    return math.atan2(-d.dx, d.dy);
  }

  /// Turn about the long axis in radians. Odd multiples of pi show the back.
  double get yaw => _yaw;
  bool get showsBack => math.cos(_yaw) < 0;

  /// Whether the card will show its back once the turn is complete.
  bool get endsOnBack => _half.isOdd;

  /// How far the strap is stretched: 0 at its own length or slack, 1 when the
  /// clip gives.
  double get strain => ((clip - _anchor).distance - _strap).clamp(0, breaking) / breaking;

  /// The strap as points, for the painter.
  Iterable<Offset> get strap => _now.take(links + 1);

  /// Sets the card hanging at rest. With [swing] it comes in from the side.
  void hang({
    required Offset anchor,
    required double strap,
    required double rod,
    double swing = 0,
  }) {
    _anchor = anchor;
    _strap = strap;
    _rod = rod;
    _finger = null;
    final way = Offset(math.sin(swing), math.cos(swing));
    for (var i = 0; i < _now.length; i++) {
      final far = i <= links ? strap * i / links : strap + rod;
      _now[i] = _before[i] = anchor + way * far;
    }
    _still = 0;
    notifyListeners();
  }

  /// Takes hold of the card at [at].
  void grab(Offset at) {
    final axis = (_foot - clip) / _rod;
    final d = at - clip;
    _along = (d.dx * axis.dx + d.dy * axis.dy).clamp(0, _rod);
    _aside = d.dx * axis.dy - d.dy * axis.dx;
    _finger = at;
    _still = 0;
  }

  void drag(Offset to) => _finger = to;

  /// Lets go. The points keep the speed they had, so a throw stays a throw.
  void release() {
    _finger = null;
    _still = 0;
  }

  /// Turns the card over, to the right when [way] is positive.
  void flip([int way = 1]) {
    _half += way.sign;
    _yawSpeed += way.sign * 3;
    _still = 0;
  }

  /// Shows a side at once, for when motion is turned down.
  void turnTo({required bool back}) {
    _half = back ? 1 : 0;
    _yaw = _half * math.pi;
    _yawSpeed = 0;
    notifyListeners();
  }

  /// Moves everything on by [seconds].
  void advance(double seconds) {
    _left += math.min(seconds, .05);
    while (_left >= _dt) {
      _left -= _dt;
      _step();
    }
    notifyListeners();
  }

  void _step() {
    const fall = Offset(0, _gravity * _dt * _dt);
    for (var i = 1; i < _now.length; i++) {
      final keep = i >= links ? .9875 : .98;
      final v = (_now[i] - _before[i]) * keep;
      _before[i] = _now[i];
      _now[i] += v + fall;
    }
    _now[0] = _before[0] = _anchor;

    for (var n = 0; n < 16; n++) {
      for (var i = 0; i < links; i++) {
        // The strap can go slack but resists being stretched.
        _pull(i, i + 1, _strap / links, i == 0 ? 0 : 1, i + 1 == links ? .1 : 1, slack: true);
      }
      _pull(links, links + 1, _rod, 1, 1);
      if (_finger case final finger?) _hold(finger);
    }
    if (_finger == null) {
      final d = clip - _anchor;
      final over = d.distance - _strap;
      if (over > 0) _now[links] -= d / d.distance * over * .3;
    }

    final speed = (clip.dx - _before[links].dx) / _dt;
    final twist = (speed * .00032).clamp(-.42, .42);
    _yawSpeed += ((_half * math.pi + twist - _yaw) * 95 - _yawSpeed * 9.5) * _dt;
    _yaw += _yawSpeed * _dt;

    final moved =
        math.max((clip - _before[links]).distance, (_foot - _before[links + 1]).distance) +
        _yawSpeed.abs() * .02;
    _still = moved < .012 ? _still + 1 : 0;
  }

  /// Brings two points to [length] apart, moving each by its share.
  void _pull(int a, int b, double length, double lightA, double lightB, {bool slack = false}) {
    final d = _now[b] - _now[a];
    final far = d.distance;
    if (far < .001 || (slack && far <= length)) return;
    final fix = d * ((far - length) / far / (lightA + lightB));
    _now[a] += fix * lightA;
    _now[b] -= fix * lightB;
  }

  /// Puts the held part of the card exactly under the finger.
  void _hold(Offset finger) {
    final axis = (_foot - clip) / (_foot - clip).distance;
    final at = clip + axis * _along + Offset(axis.dy, -axis.dx) * _aside;
    final d = finger - at;
    final f = _along / _rod;
    final share = (1 - f) * (1 - f) + f * f;
    _now[links] += d * ((1 - f) / share);
    _now[links + 1] += d * (f / share);
  }
}
