import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';
import 'buildings.dart';
import 'campus_life.dart';
import 'grounds.dart';
import 'iso.dart';
import 'layout.dart';
import 'place_springs.dart';
import 'vehicles.dart';

/// The drawing of the whole campus. What stands still is painted once and kept,
/// one picture per place; people, buses, smoke and flags are painted every
/// frame between them, so a walker can pass behind a building.
class CampusPlate {
  ui.Picture? _ground;
  ui.Picture? _wall;
  final List<ui.Picture?> _trees = List.filled(Layout.order.length + 1, null);
  final Map<String, (Object, ui.Picture)> _places = {};
  SkyTone _tone = SkyTone.at(12);
  CampusLife? _life;
  int _minute = -1;

  SkyTone get tone => _tone;

  static ui.Picture _record(SkyTone tone, void Function(IsoBrush b) paint) {
    final recorder = ui.PictureRecorder();
    paint(IsoBrush(Canvas(recorder), tone));
    return recorder.endRecording();
  }

  /// The gap between the buildings that a thing at [at] is painted in, counted
  /// from back to front.
  static int slotOf(Offset at) {
    if (at.dy > planSize * .975 || at.dx > planSize * .985) return Layout.order.length + 1;
    var slot = 0;
    for (final (i, p) in Layout.order.indexed) {
      final r = Layout.plot(p.id);
      if ((at.dx >= r.right || at.dy >= r.bottom) && at.dx > r.left - 4 && at.dy > r.top - 4) {
        slot = i + 1;
      }
    }
    return slot;
  }

  /// Takes over the state of the campus, and repaints the kept pictures that
  /// have changed since the last call. Call it before [paint].
  void show(CampusLife life, double dim) {
    final minute = (life.hour * 60).round();
    final tone = SkyTone.at(life.hour, dim: dim);
    final relit = tone != _tone || _ground == null;
    if (relit) {
      _tone = tone;
      _ground?.dispose();
      _wall?.dispose();
      _ground = _record(tone, (b) {
        paintGrounds(b);
        for (final t in outside) {
          paintPlant(b, t);
        }
        for (final (x, y) in lamps) {
          b.pool(Offset(x * planSize, y * planSize), 30);
        }
      });
      _wall = _record(tone, paintNearWall);
      for (var i = 0; i < _trees.length; i++) {
        _trees[i]?.dispose();
        _trees[i] = _record(tone, (b) {
          final here = <(double, void Function())>[
            for (final t in trees)
              if (slotOf(Offset(t.$1, t.$2) * planSize) == i) (t.$1 + t.$2, () => paintPlant(b, t)),
            for (final (x, y) in lamps)
              if (slotOf(Offset(x, y) * planSize) == i)
                (x + y, () => paintLamp(b.canvas, iso(x * planSize, y * planSize), 17, tone)),
          ]..sort((a, z) => a.$1.compareTo(z.$1));
          for (final (_, paint) in here) {
            paint();
          }
        });
      }
    }
    for (final p in Layout.order) {
      final look = life.lookOf(p.id);
      final old = _places[p.id];
      if (!relit && old != null && old.$1 == look && (p.id != 'admin' || minute == _minute)) {
        continue;
      }
      old?.$2.dispose();
      _places[p.id] = (look, _record(tone, (b) => paintPlace(b, p.id, life)));
    }
    _minute = minute;
    _life = life;
  }

  /// Paints the campus as [show] was last told. [trail] paints a walk on the
  /// ground, and [walker] is where somebody on it stands and how to paint them.
  void paint(
    Canvas canvas,
    double time,
    PlaceSprings springs, {
    void Function(IsoBrush b)? trail,
    (Offset, void Function(IsoBrush b))? walker,
  }) {
    final life = _life;
    if (life == null) return;
    final b = IsoBrush(canvas, _tone);
    canvas.drawPicture(_ground!);
    trail?.call(b);

    final sprites = List.generate(Layout.order.length + 2, (_) => <(double, void Function())>[]);
    void add(Offset at, void Function() paint) => sprites[slotOf(at)].add((at.dx + at.dy, paint));
    var barrier = life.coming ? 1.0 : 0.0;
    for (final i in life.running) {
      final bus = _busAt(i, time);
      if (bus == null) continue;
      final (at, toward) = bus;
      add(at, () => paintIsoBus(b, at, toward, busColors[i]));
      final near = (at - const Offset(planSize * .5, planSize * .985)).distance;
      barrier = math.max(barrier, ((62 - near) / 24).clamp(0, 1));
    }
    for (var i = 0; i < (life.bustle * _strolls.length).round(); i++) {
      final (at, right) = _strollerAt(i, time);
      add(
        at,
        () => paintWalker(
          canvas,
          iso(at.dx, at.dy),
          13 - i % 3 * .5,
          _tone,
          wear: _wear[i % _wear.length],
          skin: _skin[i % _skin.length],
          bag: i % 3 == 0 ? const Color(0xFF3B3350) : null,
          phase: time * 2 + i,
          right: right,
        ),
      );
    }
    if (walker case (final at, final paint)) add(at, () => paint(b));

    for (var i = 0; i <= Layout.order.length; i++) {
      canvas.drawPicture(_trees[i]!);
      _drawAll(sprites[i]);
      if (i == Layout.order.length) break;
      final id = Layout.order[i].id;
      final lift = springs.liftOf(id);
      canvas.save();
      if (lift != 0) {
        final r = Layout.plot(id);
        final foot = iso(r.right, r.bottom);
        canvas
          ..translate(foot.dx, foot.dy - math.max(0, lift))
          ..scale(1 - lift * .004, 1 + lift * .009)
          ..translate(-foot.dx, -foot.dy);
      }
      canvas.drawPicture(_places[id]!.$2);
      _alive(b, id, life, time, barrier);
      canvas.restore();
    }
    canvas.drawPicture(_wall!);
    _drawAll(sprites.last);
  }

  static void _drawAll(List<(double, void Function())> sprites) {
    sprites.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, paint) in sprites) {
      paint();
    }
  }

  static const _wear = [
    Color(0xFFDB3515),
    Color(0xFF2F6FE0),
    Color(0xFFF2B21E),
    Color(0xFF1E9E86),
    Color(0xFFD65A9E),
    Color(0xFF6D55D8),
    Color(0xFFFFF4E2),
  ];
  static const _skin = [Color(0xFFC98B5E), Color(0xFF8D5A3B), Color(0xFFDDA77B), Color(0xFFA9714A)];

  static final _strolls = [
    for (final (a, z) in const [
      ('kaveri', 'banyan'),
      ('gate', 'library'),
      ('narmada', 'canteen'),
      ('banyan', 'canteen'),
      ('hall', 'library'),
      ('clinic', 'canteen'),
      ('out', 'banyan'), //
      ('library', 'kaveri'),
      ('ground', 'banyan'),
      ('bus', 'banyan'),
      ('kaveri', 'library'),
      ('hall', 'canteen'),
      ('side', 'canteen'),
      ('gate', 'hall'),
      ('narmada', 'library'), ('banyan', 'bus'), ('canteen', 'banyan'), ('ground', 'kaveri'),
    ])
      Track(Layout.way(a, z)),
  ];

  /// Where person [i] is, and whether they face right. Everybody walks to and
  /// fro between two doors, a little to one side of the path.
  static (Offset, bool) _strollerAt(int i, double time) {
    final track = _strolls[i];
    final d = (time * (7 + i % 4) + i * 53) % (track.length * 2);
    final back = d > track.length;
    final (at, dir) = track.at(back ? track.length * 2 - d : d);
    final way = back ? -dir : dir;
    return (at + Offset(-way.dy, way.dx) * (1.2 + i % 3 * .7), way.dx - way.dy > 0);
  }

  static final _out = Track(const [
    Offset(planSize * .725, planSize * .86),
    Offset(planSize * .5, planSize * .86),
    Offset(planSize * .5, planSize * 1.075),
    Offset(planSize * -1.6, planSize * 1.075),
  ]);
  static final _home = Track(const [
    Offset(planSize * 1.9, planSize * 1.045),
    Offset(planSize * .515, planSize * 1.045),
    Offset(planSize * .515, planSize * .845),
    Offset(planSize * .725, planSize * .845),
  ]);

  /// Where a bus is and which way it heads, or null while it is out of the
  /// picture. It leaves by the gate towards Lake Road, and comes back from town
  /// a while later.
  static (Offset, Offset)? _busAt(int route, double time) {
    const speed = 26.0;
    final round = _out.length + _home.length + 260;
    final d = (time * speed + route * round * .37 + 140) % round;
    if (d < _out.length) return _out.at(d);
    if (d < _out.length + 200) return null;
    if (d < _out.length + 200 + _home.length) return _home.at(d - _out.length - 200);
    return null;
  }

  /// The parts of a place that never stand still.
  void _alive(IsoBrush b, String id, CampusLife life, double time, double barrier) {
    final r = Layout.plot(id);
    if (life.hosting.contains(id)) _pennants(b, id, r, time);
    switch (id) {
      case 'canteen':
        _smoke(b, iso(r.left + 12, r.top + 6, 36), life.orders, time);
      case 'gate':
        paintBarrier(b, Offset(planSize * .5 + 12, r.bottom + 5), 25, barrier);
      case 'ground'
          when life.onNow.contains(id) ||
              (life.hour > 15.5 && life.hour < 19) ||
              (life.hour > 6 && life.hour < 8.5):
        _players(b, r.center, time);
      case 'clinic':
        // People waiting on the bench outside.
        for (var i = 0; i < math.min(life.queue, 5); i++) {
          paintWalker(
            b.canvas,
            iso(r.left + 3 + i * 4.2, r.bottom + 3),
            11.5,
            _tone,
            wear: _wear[(i + 2) % _wear.length],
            skin: _skin[i % _skin.length],
            right: true,
          );
        }
    }
  }

  /// Smoke from the canteen. More orders on the rail make more puffs, nine at
  /// most.
  static void _smoke(IsoBrush b, Offset from, int orders, double time) {
    final n = math.min(2 + orders, 9);
    for (var i = 0; i < n; i++) {
      final t = (time * .16 + i / n) % 1;
      final o = from + Offset(math.sin(time * .7 + i * 1.3) * 2.4 * t + t * t * 17, -t * 34);
      b.canvas.drawCircle(
        o,
        1.6 + t * 5.4,
        b.fill(const Color(0xFFFFFFFF))
          ..color = b.tone
              .on(const Color(0xFFFFF8F0))
              .withValues(alpha: .62 * (1 - t) * math.min(1, t * 6)),
      );
    }
  }

  /// Strings of little flags on a place that has an event today.
  static void _pennants(IsoBrush b, String id, Rect r, double time) {
    const tints = [
      Color(0xFFDB3515),
      Color(0xFFF2B21E),
      Color(0xFF2F6FE0),
      Color(0xFFE8456B),
      Color(0xFF1E9E86),
    ];
    final z = id == 'ground' ? 0.0 : Layout.heightOf(id) * (id == 'library' ? .62 : .94);
    final posts = [
      iso(r.left + 2, r.bottom - 2, z + 14),
      iso(r.right - 2, r.bottom - 2, z + 14),
      iso(r.right - 2, r.top + 2, z + 14),
    ];
    for (final p in posts) {
      b.canvas.drawLine(p, p + const Offset(0, 14), b.line(const Color(0xFFFFF4E2), 1));
    }
    for (var s = 0; s < 2; s++) {
      final a = posts[s], e = posts[s + 1];
      final sag = 5 + math.sin(time * 1.3 + s) * 1.2;
      Offset at(double t) => Offset.lerp(a, e, t)! + Offset(0, math.sin(t * math.pi) * sag);
      final rope = Path()..moveTo(a.dx, a.dy);
      for (var i = 1; i <= 8; i++) {
        rope.lineTo(at(i / 8).dx, at(i / 8).dy);
      }
      b.canvas.drawPath(rope, b.line(const Color(0xFFFFF4E2), .5));
      for (var i = 0; i < 6; i++) {
        final f = at((i + .25) / 6.2), g = at((i + .85) / 6.2);
        final swing = math.sin(time * 3 + i * 1.1) * .9;
        b.poly([
          f,
          g,
          Offset((f.dx + g.dx) / 2 + swing, (f.dy + g.dy) / 2 + 5),
        ], tints[(i + s * 2) % tints.length]);
      }
    }
  }

  /// A bowler runs in every few seconds.
  void _players(IsoBrush b, Offset mid, double time) {
    final t = (time * .22) % 1;
    final run = math.min(1.0, t * 2.6);
    void man(
      Offset at, {
      double phase = 0,
      bool right = true,
      Color wear = const Color(0xFFFFFFFF),
    }) =>
        paintWalker(b.canvas, iso(at.dx, at.dy), 10, _tone, wear: wear, phase: phase, right: right);
    man(mid + const Offset(-22, -15));
    man(mid + const Offset(30, -9), right: false);
    man(mid + const Offset(-14, 0), right: true, wear: const Color(0xFFFFE9A8));
    man(mid + Offset(38 - run * 23, 2), phase: run < 1 ? time * 4 : 0, right: false);
    man(mid + const Offset(3, 20), right: false);
    if (t > .38 && t < .62) {
      final k = (t - .38) / .24;
      final o = Offset.lerp(mid + const Offset(15, 2), mid + const Offset(-13, 0), k)!;
      b.canvas.drawCircle(
        iso(o.dx, o.dy, 7 - k * 5 + math.sin(k * math.pi) * 2),
        1.1,
        b.fill(const Color(0xFFDB3515)),
      );
    }
  }

  void dispose() {
    _ground?.dispose();
    _wall?.dispose();
    for (final t in _trees) {
      t?.dispose();
    }
    for (final (_, p) in _places.values) {
      p.dispose();
    }
  }
}
