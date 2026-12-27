import 'dart:math' as math;

import '../../../core/core.dart';
import 'ward_day.dart';

/// How the kite flies at each [Spot]: where in the free sky, how large, and
/// how restless the wind is.
class _Air {
  const _Air(
    this.x,
    this.y,
    this.size, {
    this.sway = 7,
    this.pace = 1,
    this.slack = 1.035,
    this.wind = 150,
  });
  final double x;

  /// 0 is as high as the kite can go, 1 as low as it can go and still leave room
  /// for its tail.
  final double y;
  final double size;
  final double sway;
  final double pace;
  final double slack;
  final double wind;
}

const _airs = {
  Spot.classroom: _Air(.7, 0, 1, wind: 115),
  Spot.campus: _Air(.58, .4, 1, sway: 10, wind: 190),
  Spot.library: _Air(.64, .3, .95, sway: 5),
  Spot.clinic: _Air(.5, .75, 1.02, sway: 4, wind: 110, slack: 1.06),
  Spot.room: _Air(.54, .5, 1.08, sway: 6, wind: 170, slack: 1.06),
  Spot.out: _Air(.8, .1, .62, sway: 6, wind: 90),
  Spot.late: _Air(.66, .12, .72, sway: 15, pace: 3.4, slack: 1.004, wind: 330),
  Spot.night: _Air(.5, 1, 1, sway: 0, wind: 0, slack: 1.12),
};

/// A kite on a real string. The kite is a weight on a spring in the wind; the
/// string and the tail are chains of points that keep their length.
///
/// It moves only while [time] moves, so it stops when the campus is calm.
class KiteFlight extends ChangeNotifier {
  KiteFlight(this._time) {
    _time.addListener(_tick);
  }

  ValueNotifier<double> _time;
  late double _last = _time.value;

  /// [Ambient.of] hands out another clock when the scene is covered. The kite
  /// goes on from where it was.
  ValueNotifier<double> get time => _time;
  set time(ValueNotifier<double> to) {
    if (to == _time) return;
    _time.removeListener(_tick);
    _time = to..addListener(_tick);
    _last = to.value;
  }

  /// Called when the paper message reaches the kite.
  VoidCallback? onDelivered;

  Size size = Size.zero;
  Offset hand = Offset.zero;

  /// Top of the wall the kite leans on at night, measured from the top.
  double wall = 0;

  /// Top of the roofs the tail stays clear of, measured from the top.
  double roofs = 0;
  Spot spot = Spot.campus;

  /// Lines of the headline, which the kite flies beside or below.
  List<Rect> _words = const [];

  /// Where the weight on the spring is. The kite is drawn there, except while it
  /// flies a loop.
  Offset _body = Offset.zero;
  Offset _speed = Offset.zero;
  double _lean = 0;
  double scale = 1;

  /// How far through a loop the kite is, from 0 to 1, or null. It flies one when
  /// the paper message has reached it.
  double? _loop;
  double get _turned => _loop == null ? 0 : 2 * math.pi * Curves.easeInOut.transform(_loop!);

  Offset get kite => _body + Offset(1 - math.cos(_turned), -math.sin(_turned)) * (24 * scale);
  double get tilt => _lean + _turned;

  static const _links = 16;
  final string = List.filled(_links + 1, Offset.zero);
  final _stringBefore = List.filled(_links + 1, Offset.zero);

  /// The joints of the tail, two for every bow.
  List<Offset> tail = [];
  List<Offset> _tailBefore = [];

  /// Distance between two joints of the tail, and the wind that carries them.
  double _gap = 12, _wind = 0;
  double _gapGoal = 12, _windGoal = 0;

  /// How far the paper message has climbed, or null when there is none.
  double? note;

  /// Seconds since the kite took off. The bows appear on the tail one by one
  /// after that.
  double aloft = 0;

  Offset? _finger;

  /// Joint of the string under the finger, or null when the kite itself is.
  int? _heldLink;
  Offset _grip = Offset.zero;

  static const radius = 41.0;
  static const _step = 1 / 90;

  bool get held => _finger != null;
  bool get down => spot == Spot.night;
  _Air get _air => _airs[spot]!;

  /// Everything is a little smaller on a short scene.
  double get _fit => (size.height / 455).clamp(.76, 1);

  /// Where the kite would rest without wind.
  Offset anchor = Offset.zero;

  Offset _findAnchor() {
    final r = radius * _air.size * _fit;
    var x = size.width * _air.x;
    if (down) return Offset(x, wall - r * 1.1);
    double ceiling(double x) {
      var top = 112.0;
      for (final w in _words) {
        if (w.right > x - r - 12) top = math.max(top, w.bottom);
      }
      return top + r + 8 + _air.sway * .5;
    }

    // The kite moves to the right when a short line of the headline leaves
    // clearly more sky there.
    var top = ceiling(x);
    for (var other = x + 8; other < size.width - r - 14; other += 8) {
      final higher = ceiling(other);
      if (top - higher > (other - x) * .6 + 12) (x, top) = (other, higher);
    }
    final low = math.max(top, roofs - r * 1.12 - 42 * _fit);
    return Offset(x, top + (low - top) * _air.y);
  }

  static const _tailWeight = 125.0;

  /// Cuts the tail and picks the wind so that the whole day flies between the
  /// roofs and the edge of the picture. With little sky below the kite it
  /// blows harder, near the edge it drops.
  void _trim() {
    final links = tail.length - 1;
    final s = _air.size * _fit;
    final right = math.max(30.0, size.width - anchor.dx - 34);
    final down = math.max(9.0, roofs - anchor.dy - radius * 1.12 * s);
    final gap = math.min(12, 160 / tail.length) * (.45 + .55 * s) * _fit;
    _gapGoal = math.min(gap, math.sqrt(right * right + down * down) / links);
    if (this.down) return;
    final long = _gapGoal * links;
    final steep = math.acos(math.min(1.0, right / long)),
        flat = math.asin(math.min(1.0, down / long));
    final angle = math.min(
      math.max(math.atan2(_tailWeight, _air.wind), steep),
      math.max(steep, flat),
    );
    _windGoal = _tailWeight / math.tan(angle);
  }

  /// How far the kite is pulled below its place.
  double get pull => kite.dy - anchor.dy;

  /// Bottom corner of the kite, where the tail is tied.
  Offset get _heel => down
      ? Offset(kite.dx + 6, wall - 7)
      : kite + Offset.fromDirection(tilt + math.pi / 2, radius * 1.12 * scale);

  void setUp({
    required Size size,
    required List<Rect> words,
    required double wall,
    required double roofs,
    required Offset hand,
    required Spot spot,
    required int bows,
    required bool still,
  }) {
    final fresh = this.size != size || tail.isEmpty;
    final joints = math.max(bows * 2 + 2, 6);
    final changed = this.spot != spot || joints != tail.length;
    this
      ..size = size
      ..hand = hand
      ..wall = wall
      ..roofs = roofs
      ..spot = spot
      .._words = words;
    anchor = _findAnchor();
    if (joints != tail.length) {
      final from = tail.isEmpty ? anchor : tail.last;
      tail = [
        for (var i = 0; i < joints; i++)
          i < tail.length ? tail[i] : from + Offset(4.0 * i, 6.0 * i),
      ];
      _tailBefore = [...tail];
    }
    _trim();
    if (fresh || (changed && still)) settle();
  }

  /// Runs the simulation ahead at once, until the kite, the string and the tail
  /// have come to rest.
  void settle() {
    _body = anchor;
    scale = _air.size * _fit;
    _gap = _gapGoal;
    _wind = _windGoal;
    _speed = Offset.zero;
    _loop = null;
    aloft = 9;
    for (var i = 0; i <= _links; i++) {
      string[i] = _stringBefore[i] = Offset.lerp(hand, kite, i / _links)!;
    }
    for (var i = 0; i < tail.length; i++) {
      tail[i] = _tailBefore[i] = _heel + Offset(i * _gap * .8, down ? 0 : i * _gap * .5);
    }
    for (var i = 0; i < 260; i++) {
      _advance(_step, time.value);
    }
    notifyListeners();
  }

  void _tick() {
    final passed = time.value - _last;
    _last = time.value;
    if (size.isEmpty || passed <= 0) return;
    final n = (passed / _step).ceil().clamp(1, 9);
    final dt = math.min(passed / n, _step);
    for (var i = 0; i < n; i++) {
      _advance(dt, time.value - passed + passed * (i + 1) / n);
    }
    aloft += passed;
    if (_loop case final was?) {
      final on = was + passed / .85;
      _loop = on < 1 ? on : null;
    }
    if (note case final climb?) {
      final up = climb + passed * (.55 + climb * .9);
      note = up >= 1 ? null : up;
      if (up >= 1) {
        _loop = 0;
        onDelivered?.call();
      }
    }
    notifyListeners();
  }

  void _advance(double dt, double t) {
    final air = _air;
    final ease = math.min(1.0, dt * 1.8);
    scale += (air.size * _fit - scale) * ease;
    _gap += (_gapGoal - _gap) * ease;
    _wind += (_windGoal - _wind) * ease;
    final finger = _finger;
    if (finger != null && _heldLink == null) {
      final to = finger + _grip;
      _speed = Offset.lerp(_speed, (to - _body) / dt * .2, .4)!;
      _body = to;
    } else {
      final w = t * air.pace;
      final drift = Offset(
        math.sin(w * .9) * air.sway + math.sin(w * 2.3 + 1) * air.sway * .35,
        math.cos(w * 1.27) * air.sway * .6,
      );
      var goal = anchor + drift;
      // Pulling the string brings the kite along.
      if (finger != null) goal += (finger - _grip) * .85;
      final k = finger != null ? 90.0 : 26.0;
      final drag = finger != null ? 12.0 : 2.6;
      _speed += ((goal - _body) * k - _speed * drag) * dt;
      _body += _speed * dt;
    }
    final lean = down
        ? .16
        : -.16 +
              math.sin(t * air.pace * 1.1) * .035 * (air.sway / 6) +
              (_speed.dx * .0022).clamp(-.7, .7);
    _lean += (lean - _lean) * math.min(1, dt * 9);

    _swing(
      string,
      _stringBefore,
      dt,
      gravity: 130,
      wind: down ? 0 : 26 * math.sin(t * 1.4),
      keep: .985,
    );
    string
      ..[0] = hand
      ..[_links] = kite;
    final link = (kite - hand).distance * air.slack / _links;
    for (var pass = 0; pass < 7; pass++) {
      for (var i = 0; i < _links; i++) {
        _hold(
          string,
          i,
          link,
          fixA: i == 0 || i == _heldLink,
          fixB: i + 1 == _links || i + 1 == _heldLink,
        );
      }
      if (finger != null && _heldLink != null) string[_heldLink!] = finger;
    }

    final beat = t * math.sqrt(air.pace);
    final gust = down
        ? 0.0
        : _wind +
              math.min(_wind, air.wind) *
                  (.2 + .3 * math.sin(beat * 1.7) + .18 * math.sin(beat * 4.1));
    _swing(
      tail,
      _tailBefore,
      dt,
      gravity: down ? 420 : _tailWeight,
      wind: gust,
      keep: down ? .93 : .972,
      ripple: down ? 0 : 70 * (_wind / 150).clamp(1, 2.6),
      t: beat,
    );
    tail[0] = _heel;
    for (var pass = 0; pass < 6; pass++) {
      for (var i = 0; i + 1 < tail.length; i++) {
        _hold(tail, i, _gap, fixA: i == 0, fixB: false);
      }
    }
    // Once the kite is down, its tail lies along the top of the wall.
    final floor = down ? wall - 7 : size.height - 24;
    for (var i = 1; i < tail.length; i++) {
      if (tail[i].dy > floor) tail[i] = Offset(tail[i].dx, floor);
    }
  }

  void _swing(
    List<Offset> x,
    List<Offset> before,
    double dt, {
    required double gravity,
    required double wind,
    required double keep,
    double ripple = 0,
    double t = 0,
  }) {
    for (var i = 1; i < x.length; i++) {
      final here = x[i];
      final lift = ripple == 0 ? 0.0 : math.sin(t * 5.2 - i * .62) * ripple;
      x[i] = here + (here - before[i]) * keep + Offset(wind, gravity + lift) * dt * dt;
      before[i] = here;
    }
  }

  static void _hold(
    List<Offset> x,
    int i,
    double length, {
    required bool fixA,
    required bool fixB,
  }) {
    final d = x[i + 1] - x[i];
    final now = d.distance;
    if (now < .001 || fixA && fixB) return;
    final fix = d * ((now - length) / now);
    if (fixA) {
      x[i + 1] -= fix;
    } else if (fixB) {
      x[i] += fix;
    } else {
      x[i] += fix * .5;
      x[i + 1] -= fix * .5;
    }
  }

  /// Where the bow with this [index] sits and which way the tail runs there.
  (Offset, double) bow(int index) {
    final i = math.min(index * 2 + 2, tail.length - 2);
    return (tail[i], (tail[i + 1] - tail[i - 1]).direction);
  }

  /// The bow nearest to [at], if a finger there would mean it.
  int? bowAt(Offset at, int count) {
    int? best;
    var near = 26.0;
    for (var i = 0; i < count; i++) {
      final d = (bow(i).$1 - at).distance;
      if (d < near) (best, near) = (i, d);
    }
    return best;
  }

  /// Whether a finger at [at] would take hold of the kite or its string.
  bool catches(Offset at) =>
      !down && ((at - kite).distance < radius * scale + 12 || _linkAt(at) != null);

  int? _linkAt(Offset at) {
    int? best;
    var near = 24.0;
    for (var i = 2; i < _links; i++) {
      final d = (string[i] - at).distance;
      if (d < near) (best, near) = (i, d);
    }
    return best;
  }

  void grab(Offset at) {
    final onKite = (at - kite).distance < radius * scale + 12;
    _heldLink = onKite ? null : _linkAt(at);
    _grip = onKite ? kite - at : at;
    _finger = at;
    notifyListeners();
  }

  void drag(Offset at) {
    // The roofs and the edge of the sky are as far as it goes.
    _finger = Offset(at.dx.clamp(20, size.width - 20), at.dy.clamp(120, wall + 8));
    if (!_moving) _advanceStill();
    notifyListeners();
  }

  void letGo(Offset speed) {
    _finger = null;
    _heldLink = null;
    final v = speed.distance;
    _speed = v > 900 ? speed * (900 / v) : speed;
    if (!_moving) settle();
    notifyListeners();
  }

  bool _moving = true;

  /// Whether motion is switched off. The kite still follows a finger then, and
  /// goes back to its place at once.
  set calm(bool value) => _moving = !value;

  void _advanceStill() {
    for (var i = 0; i < 24; i++) {
      _advance(_step, time.value);
    }
  }

  /// Sends the paper message up the string.
  void sendNote() => note ??= 0;

  @override
  void dispose() {
    time.removeListener(_tick);
    super.dispose();
  }
}
