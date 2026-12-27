import 'dart:math' as math;

import '../../../core/core.dart';
import '../bus/bus_art.dart';
import '../bus/bus_sides.dart';
import 'checks.dart';
import 'roof.dart';

const _wide = 88.0;

/// How the bus stands in front of you: how far you have walked round it, how
/// large it is and where the ground is. It turns points on the bus into points
/// on the screen.
class BusView {
  BusView(this.size, double clear, this.turn) {
    // Up close at the front and the back, a step away along the sides, and
    // with the luggage and the ladder below the headline.
    final side = math.cos(turn * math.pi / 2).abs();
    final room = size.height - 36 - clear, tall = (room * .88 - 20) / 111;
    final long = math.min((size.width - 52) / busLength, math.min(tall, room * .0066)),
        short = math.min((size.width * .5) / _wide, math.min(tall, room * .0068));
    scale = short + (long - short) * Curves.easeInOut.transform(side);
    ground = size.height - 50 - (room - 100 * scale) * .12;
    _view = Matrix4.identity()
      ..translateByDouble(size.width / 2, ground - 40 * scale, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..setEntry(3, 2, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 620))
      ..rotateY(-turn * math.pi / 2);
  }
  final Size size;

  /// Quarter turns walked, counted from the side with the door.
  final double turn;
  late final double scale, ground;
  late final Matrix4 _view;

  /// The transform that puts the flat drawing of [side] in its place on the
  /// screen.
  Matrix4 onto(Side side) {
    final m = switch (side) {
      Side.door => (Matrix4.identity()..translateByDouble(-busLength / 2, -60, _wide / 2, 1)),
      Side.front =>
        (Matrix4.identity()
          ..translateByDouble(busLength / 2 - 11, -60, _wide / 2, 1)
          ..rotateY(math.pi / 2)
          // The windscreen leans back.
          ..multiply(Matrix4.identity()..setEntry(2, 1, 11 / 86))),
      Side.driver =>
        (Matrix4.identity()
          ..translateByDouble(busLength / 2, -60, -_wide / 2, 1)
          ..rotateY(math.pi)),
      Side.back =>
        (Matrix4.identity()
          ..translateByDouble(-busLength / 2, -60, -_wide / 2, 1)
          ..rotateY(-math.pi / 2)),
    };
    return _view.multiplied(m);
  }

  /// How squarely [side] faces you: 1 straight on, 0 edge on, -1 turned away.
  double facing(Side side) => math.cos((turn - side.turn) * math.pi / 2);

  /// Where the point [at] on the drawing of [side] is on the screen.
  Offset spot(Side side, Offset at) => MatrixUtils.transformPoint(onto(side), at);

  /// Where a point in space is on the screen. [at] runs along the bus and
  /// across it, from its middle, [y] down from its middle.
  Offset point(Offset at, double y) {
    final m = _view.storage, w = depth(at);
    return Offset(
      (m[0] * at.dx + m[4] * y + m[8] * at.dy + m[12]) / w,
      (m[1] * at.dx + m[5] * y + m[9] * at.dy + m[13]) / w,
    );
  }

  /// How far away something is that stands [at] a place. It grows with the
  /// distance and is 1 in the middle of the bus.
  double depth(Offset at) =>
      _view.storage[3] * at.dx + _view.storage[11] * at.dy + _view.storage[15];

  /// The ground around the bus, as a sheet with the bus in the middle.
  Matrix4 get floor => _view.multiplied(
    Matrix4.identity()
      ..translateByDouble(0, 40, 0, 1)
      ..rotateX(math.pi / 2),
  );
}

/// The part of the bus that is showing what it does, such as a door that opens
/// and shuts, and how far through that it is, 0 to 1.
typedef Poke = ({Check? part, double t});

/// The bus as a box you can walk around. Each side is a flat drawing, put in
/// its place in space.
class BoxBusPainter extends CustomPainter {
  BoxBusPainter({
    required this.view,
    required this.art,
    required this.tone,
    required ValueNotifier<double> time,
    required this.poke,
    required this.driver,
  }) : super(repaint: Listenable.merge([time, poke]));
  final BusView view;
  final BusSides art;
  final SkyTone tone;
  final ValueNotifier<Poke> poke;
  final Face driver;

  double _of(Check c) => poke.value.part == c ? math.sin(poke.value.t * math.pi) : 0;

  @override
  void paint(Canvas canvas, Size size) {
    _yard(canvas, size);
    final roof = RoofPainter(view, tone)..paintLoad(canvas);
    final behind = view.spotFacesAway(Side.back);
    if (behind) roof.paintLadder(canvas);
    for (final side in Side.values) {
      if (view.spotFacesAway(side)) continue;
      canvas
        ..save()
        ..transform(view.onto(side).storage);
      switch (side) {
        case Side.door:
          art.paintSide(
            canvas,
            tone,
            door: _of(Check.doors),
            aid: _of(Check.aid),
            kick: _of(Check.tyres),
          );
        case Side.driver:
          art.paintSide(
            canvas,
            tone,
            mirrored: true,
            driver: driver,
            braking: _of(Check.brakes) > .3,
          );
        case Side.front:
          art.paintFront(canvas, tone, driver: driver, lamps: _of(Check.lights));
        case Side.back:
          art.paintBack(
            canvas,
            tone,
            braking: _of(Check.brakes) > .3,
            swing: _of(Check.extinguisher),
          );
      }
      // Sides that turn away from the light get darker.
      canvas
        ..drawPath(
          BusSides.outlineOf(
            side == Side.door || side == Side.driver,
            mirrored: side == Side.driver,
          ),
          Paint()
            ..color = const Color(0xFF16143A)
                .withValues(alpha: .34 * (1 - view.facing(side)).clamp(0, 1)),
        )
        ..restore();
    }
    if (!behind) roof.paintLadder(canvas);
  }

  /// The ground with the marked bay that the bus is parked in, and its shadow.
  void _yard(Canvas canvas, Size size) {
    final far = view.ground - 40;
    final p = Paint();
    canvas
      ..drawRect(
        Rect.fromLTRB(0, far, size.width, size.height),
        p..color = tone.on(const Color(0xFF8D8798)),
      )
      ..save()
      ..clipRect(Rect.fromLTRB(0, far, size.width, size.height))
      ..transform(view.floor.storage);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = tone.on(const Color(0xFFFFD23F));
    canvas
      ..drawRect(
        const Rect.fromLTRB(-146, -66, 146, 66),
        p..color = tone.on(const Color(0xFF7D778A)),
      )
      ..drawRect(const Rect.fromLTRB(-146, -66, 146, 66), line)
      ..drawRRect(
        RRect.fromLTRBR(-130, -48, 130, 48, const Radius.circular(12)),
        p..color = const Color(0xFF120C20).withValues(alpha: .4),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(BoxBusPainter old) =>
      old.view.turn != view.turn ||
      old.view.size != view.size ||
      old.view.ground != view.ground ||
      old.tone != tone ||
      old.art != art;
}

extension on BusView {
  /// Whether [side] cannot be seen. With perspective that happens a little before
  /// it is edge on.
  bool spotFacesAway(Side side) {
    final a = spot(side, Offset.zero),
        b = spot(side, const Offset(60, 0)),
        c = spot(side, const Offset(0, 60));
    final u = b - a, v = c - a;
    return u.dx * v.dy - u.dy * v.dx <= 0;
  }
}
