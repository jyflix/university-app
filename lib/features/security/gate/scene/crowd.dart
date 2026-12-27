import 'dart:math' as math;

import '../../../../core/core.dart';
import 'gate_layout.dart';

/// One person in the picture of the gate, standing or walking. Sent somewhere
/// else on the way, they go on from wherever they are.
class Walker {
  Walker({required this.face, required this.seed, required Spot at, this.paper, this.bag})
    : _path = [at];
  final Face face;
  final int seed;

  /// The colour of the pass in their hand.
  final Color? paper;
  final Color? bag;

  List<Spot> _path;
  double _done = 0, _long = 0;

  /// Whether they fade at the end of their way and are taken out of the [Crowd].
  bool leaves = false;
  VoidCallback? onArrive;

  bool get walking => _done < _long;
  double get progress => _long == 0 ? 1 : _done / _long;
  Spot get goal => _path.last;

  /// The way between two spots, counted in body heights. Somebody far away looks
  /// smaller, and so moves more slowly across the picture.
  static double _far(Spot a, Spot b) => (a.at - b.at).distance / ((a.tall + b.tall) / 2);

  Spot get spot {
    var left = _done;
    for (var i = 1; i < _path.length; i++) {
      final a = _path[i - 1], b = _path[i];
      final long = _far(a, b);
      if (left < long) {
        final t = left / long;
        return Spot(
          Offset.lerp(a.at, b.at, t)!,
          a.tall + (b.tall - a.tall) * t,
          inside: t < .5 ? a.inside : b.inside,
        );
      }
      left -= long;
    }
    return _path.last;
  }

  void go(List<Spot> way) {
    _path = [spot, ...way];
    _done = 0;
    _long = 0;
    for (var i = 1; i < _path.length; i++) {
      _long += _far(_path[i - 1], _path[i]);
    }
    if (_long < .02) _long = 0;
  }

  void jump(Spot to) {
    _path = [to];
    _done = _long = 0;
  }

  /// Fits the way to a picture that has changed its size, without a break in the
  /// walk: [dx] stretches it sideways, [dy] moves it down.
  void stretch(double dx, double dy) => _path = [
    for (final s in _path) Spot(Offset(s.at.dx * dx, s.at.dy + dy), s.tall, inside: s.inside),
  ];

  void _step(double seconds) {
    // Slower at the start and at the end, for about a step each.
    final ease = math.min(1.0, .35 + math.min(_done, _long - _done) * 2.4);
    _done = math.min(_long, _done + seconds * 1.3 * ease);
  }

  void paint(Canvas canvas, SkyTone tone, double time) {
    final s = spot;
    final t = time + seed % 23 * .61;
    final blink = t % (3.2 + seed % 5 * .4);
    final steps = math.max(1, (_long / .24).round());
    final gone = leaves ? ((progress - .9) / .1).clamp(0.0, 1.0) : 0.0;
    if (gone >= 1) return;
    canvas.drawOval(
      Rect.fromCenter(
        center: s.at + Offset(0, s.tall * .012),
        width: s.tall * .4,
        height: s.tall * .06,
      ),
      Paint()..color = const Color(0xFF120C20).withValues(alpha: .24),
    );
    paintFigure(
      canvas,
      s.at,
      s.tall,
      face,
      tone: tone,
      step: walking ? progress * steps : math.sin(t * .9) * .035,
      raise: paper == null || walking && leaves ? 0 : .52,
      lids: blink < .16 ? math.sin(blink / .16 * math.pi) : 0,
      bag: bag,
      held: paper == null ? null : _pass,
    );
  }

  void _pass(Canvas c) {
    final p = Paint();
    c
      ..save()
      ..rotate(-.12)
      ..drawRRect(RRect.fromLTRBR(-11, -36, 15, 0, const Radius.circular(2)), p..color = paper!)
      ..drawRect(const Rect.fromLTRB(-7, -30, 6, -26.5), p..color = Hues.slipInk)
      ..drawRect(const Rect.fromLTRB(-7, -22, 11, -20), p..color = Hues.slipInkSoft)
      ..drawRect(const Rect.fromLTRB(-7, -17, 8, -15), p..color = Hues.slipInkSoft)
      ..drawCircle(const Offset(8, -8), 4, p..color = Hues.stampInk.withValues(alpha: .7))
      ..restore();
  }
}

/// Everybody in the picture of the gate, by id. Tells its listeners to repaint
/// while somebody walks.
class Crowd extends ChangeNotifier {
  final Map<String, Walker> _people = {};

  Walker? operator [](String id) => _people[id];
  Iterable<String> get ids => _people.keys;
  bool get walking => _people.values.any((w) => w.walking);

  void add(String id, Walker w) {
    _people[id] = w;
    notifyListeners();
  }

  void remove(String id) {
    if (_people.remove(id) != null) notifyListeners();
  }

  void changed() => notifyListeners();

  void stretch(double dx, double dy) {
    for (final w in _people.values) {
      w.stretch(dx, dy);
    }
  }

  void step(double seconds) {
    final arrived = <VoidCallback>[];
    final gone = <String>[];
    for (final MapEntry(key: id, value: w) in _people.entries) {
      if (!w.walking) continue;
      w._step(seconds);
      if (w.walking) continue;
      if (w.leaves) gone.add(id);
      if (w.onArrive case final done?) {
        w.onArrive = null;
        arrived.add(done);
      }
    }
    gone.forEach(_people.remove);
    notifyListeners();
    for (final done in arrived) {
      done();
    }
  }

  List<Walker> _side({required bool inside}) => [
    for (final w in _people.values)
      if (w.spot.inside == inside) w,
  ]..sort((a, b) => a.spot.at.dy.compareTo(b.spot.at.dy));
}

/// Paints the people on one side of the bar.
class CrowdPainter extends CustomPainter {
  CrowdPainter(this.crowd, this.tone, this.time, {required this.inside})
    : super(repaint: Listenable.merge([crowd, time]));
  final Crowd crowd;
  final SkyTone tone;
  final ValueNotifier<double> time;
  final bool inside;

  @override
  void paint(Canvas canvas, Size size) {
    for (final w in crowd._side(inside: inside)) {
      w.paint(canvas, tone, time.value);
    }
  }

  @override
  bool shouldRepaint(CrowdPainter old) => old.tone != tone || old.crowd != crowd;
}
