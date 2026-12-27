import 'dart:math' as math;

/// How the train moves. It ticks by itself, one tooth a second. A finger can
/// push it on, and then it slows down until only the ticking is left. While
/// something is caught in the teeth it only shudders, and springs back when it
/// is pulled.
class Works {
  /// How many teeth the train was moved by hand.
  double _turn = 0;
  double _speed = 0;
  double _pull = 0;
  double _spring = 0;

  /// Whether a finger is on a wheel.
  bool held = false;
  bool _jammed = false;

  /// How far each wheel has come out of the train towards the viewer, 0 to 1, and
  /// how fast it moves.
  final fronts = List.filled(6, 0.0);
  final _frontSpeed = List.filled(6, 0.0);

  /// How much the works frighten the pigeon, 0 to 1. It grows when they run fast.
  double stir = 0;

  /// How fast the train still runs after a push, in teeth a second. The ticking
  /// does not count.
  double get speed => _speed;

  /// Whether something is caught in the teeth.
  bool get jammed => _jammed;

  /// How far the train has moved at [time], in teeth. [time] is in seconds.
  double travel(double time) => _turn + _give + _beat(time);

  /// How many teeth the train gives way when it is pulled while something is
  /// caught. The further it is pulled, the less it gives.
  double get _give => 1.7 * _tanh(_pull / 5);

  double _beat(double time) {
    final whole = time.floorToDouble(), part = time - whole;
    if (_jammed) return -.26 * math.exp(-part * 7) * math.sin(part * 44);
    final x = (part / .24).clamp(0.0, 1.0) - 1;
    // Each tick goes a little too far and falls back.
    return whole + 1 + x * x * (2.7 * x + 1.7);
  }

  /// Says whether something is caught in the teeth. The wheels do not jump when
  /// that changes: they go on from where they are.
  void setJammed(bool value, double time) {
    if (value == _jammed) return;
    final before = travel(time);
    _jammed = value;
    if (!value) _pull = _spring = 0;
    _turn += before - travel(time);
  }

  /// Moves the train by [teeth], with a finger on one of the wheels.
  void drag(double teeth) {
    held = true;
    _speed = 0;
    _spring = 0;
    _jammed ? _pull = (_pull + teeth).clamp(-22, 22) : _turn += teeth;
  }

  /// Takes the finger off. The train runs on with [speed] teeth a second.
  void letGo(double speed) {
    held = false;
    _jammed ? _spring = speed.clamp(-60, 60) : _speed = speed.clamp(-70, 70);
  }

  /// Gives the train a push of [speed] teeth a second, without a finger.
  void push(double speed) => letGo(speed);

  /// Moves everything on by [dt] seconds. [front] is the number of the wheel that
  /// is to come closer, or null. Returns whether anything is still moving, apart
  /// from the ticking.
  bool step(double dt, int? front) {
    var busy = held;
    if (!held && _speed != 0) {
      _turn += _speed * dt;
      // The train is heavy: it slows down gently, but does not creep at the end.
      _speed *= math.exp(-.85 * dt);
      _speed -= _speed.sign * math.min(_speed.abs(), 2.2 * dt);
      busy = true;
    }
    if (!held && _jammed && (_pull != 0 || _spring != 0)) {
      _spring += (-190 * _pull - 7 * _spring) * dt;
      _pull += _spring * dt;
      if (_pull.abs() < .03 && _spring.abs() < .4) _pull = _spring = 0;
      busy = true;
    }
    for (var i = 0; i < fronts.length; i++) {
      final goal = i == front ? 1.0 : 0.0;
      if (fronts[i] == goal && _frontSpeed[i] == 0) continue;
      _frontSpeed[i] += ((goal - fronts[i]) * 130 - _frontSpeed[i] * 17) * dt;
      fronts[i] += _frontSpeed[i] * dt;
      if ((fronts[i] - goal).abs() < .002 && _frontSpeed[i].abs() < .02) {
        fronts[i] = goal;
        _frontSpeed[i] = 0;
      }
      busy = true;
    }
    final fear = ((_speed.abs() - 16) / 14).clamp(0.0, 1.0);
    if (stir != fear) {
      stir += (fear - stir) * math.min(1, dt * (fear > stir ? 9 : 1.6));
      if ((stir - fear).abs() < .01) stir = fear;
      busy = true;
    }
    return busy;
  }

  /// Puts everything where it is going at once, for people who asked for less
  /// motion. [front] is as in [step].
  void jump(int? front) {
    _speed = _pull = _spring = stir = 0;
    for (var i = 0; i < fronts.length; i++) {
      fronts[i] = i == front ? 1 : 0;
      _frontSpeed[i] = 0;
    }
  }

  static double _tanh(double x) {
    final a = math.exp(x), b = math.exp(-x);
    return (a - b) / (a + b);
  }
}
