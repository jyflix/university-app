import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../house/house_painter.dart';

/// Where things are in the picture of one opened window.
class RoomLayout {
  RoomLayout(this.size, this.clear);
  final Size size;

  /// The line, from the top, above which there is only plain wall. The headline
  /// stands there.
  final double clear;

  Rect get opening =>
      Rect.fromLTRB(size.width * .135, clear + 24, size.width * .865, size.height - 50);

  /// The line where wall and floor meet, and the line people stand on.
  double get floor => opening.bottom - opening.height * .2;
  double get stand => opening.bottom - opening.height * .06;
  double get person => (opening.height * .74).clamp(96.0, 190.0);

  /// Where person [i] [of] one or two stands, between the bunk and the desk.
  Offset spot(int i, int of) => Offset(
    opening.left + opening.width * (of == 1 ? .52 : (i == 0 ? .42 : .63)),
    stand + (i == 0 ? 0 : 4),
  );

  @override
  bool operator ==(Object other) =>
      other is RoomLayout && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}

/// A window of the house from close by, shutters open, and the room behind it.
/// Every room has the same furniture; quilts and the picture on the wall are
/// what people brought.
class RoomPainter extends CustomPainter {
  RoomPainter({
    required this.layout,
    required this.tone,
    required this.lit,
    required this.seed,
    required this.beds,
    required this.time,
  }) : super(repaint: time);
  final RoomLayout layout;
  final SkyTone tone;

  /// Whether somebody is in, so that the lamp is on.
  final bool lit;
  final int seed;
  final int beds;
  final ValueNotifier<double> time;

  final _p = Paint();
  Paint _out(Color c) => _p..color = tone.on(c);

  /// Colours inside: as painted when somebody is in, blue and dim when not.
  Color _in(Color c) => lit
      ? Color.lerp(c, const Color(0xFFFFB65C), tone.night * .16)!
      : Color.lerp(c, const Color(0xFF23305F), .5 + tone.night * .22)!;
  Paint _fill(Color c) => _p..color = _in(c);

  static const _quilts = [
    Color(0xFFE0452A),
    Color(0xFF4F7FD0),
    Color(0xFFF2B21E),
    Color(0xFF7C5BC4),
    Color(0xFF3E9A5F),
    Color(0xFFD65A9E),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final o = layout.opening;
    canvas.drawRect(Offset.zero & size, _out(HouseColor.wall));
    // Slab of the floor above and the shade over the window.
    canvas
      ..drawRect(
        Rect.fromLTRB(o.left - 26, o.top - 19, o.right + 26, o.top - 10),
        _out(HouseColor.cream),
      )
      ..drawPath(
        Path()
          ..moveTo(o.left - 26, o.top - 10)
          ..lineTo(o.right + 26, o.top - 10)
          ..lineTo(o.right + 34, o.top + 6)
          ..lineTo(o.left - 12, o.top + 6)
          ..close(),
        _p..color = tone.on(HouseColor.shade).withValues(alpha: .16),
      );
    if (lit && tone.night > .1) {
      canvas.drawCircle(
        o.center,
        o.width * .86,
        Paint()
          ..shader = ui.Gradient.radial(
            o.center,
            o.width * .86,
            [
              HouseColor.lamp.withValues(alpha: .5 * tone.night),
              HouseColor.lamp.withValues(alpha: 0),
            ],
            [.45, 1],
          ),
      );
    }
    canvas.drawRect(o.inflate(7), _out(HouseColor.cream));
    canvas
      ..save()
      ..clipRect(o);
    _inside(canvas, o);
    canvas.restore();
    _shutter(canvas, o, true);
    _shutter(canvas, o, false);
  }

  void _inside(Canvas canvas, Rect o) {
    final f = layout.floor, u = o.height / 100;
    final dado = f - 24 * u;
    canvas
      ..drawRect(o, _fill(const Color(0xFFFFDDAE)))
      ..drawRect(Rect.fromLTRB(o.left, dado, o.right, f), _fill(const Color(0xFFF0AE76)))
      ..drawRect(
        Rect.fromLTRB(o.left, dado, o.right, dado + 1.4 * u),
        _fill(const Color(0xFFB8573A)),
      )
      ..drawRect(Rect.fromLTRB(o.left, f, o.right, o.bottom), _fill(const Color(0xFFC98A5E)))
      ..drawRect(Rect.fromLTRB(o.left, f, o.right, f + 1.6 * u), _fill(const Color(0xFF8E4B33)));
    _rug(canvas, o, u);
    _picture(canvas, Rect.fromLTWH(o.left + o.width * .45, o.top + 20 * u, 18 * u, 14 * u), u);
    _bunk(canvas, o, u);
    _desk(canvas, o, u);
    _fan(canvas, Offset(o.left + o.width * .56, o.top), u);
  }

  void _rug(Canvas canvas, Rect o, double u) {
    final y = o.bottom - 14 * u;
    final left = o.left + o.width * .3, right = o.left + o.width * .78;
    for (final (i, c) in const [
      Color(0xFFB3402E),
      Color(0xFFF1C46A),
      Color(0xFF23706C),
      Color(0xFFF1C46A),
      Color(0xFFB3402E),
    ].indexed) {
      final a = i / 5, b = (i + 1) / 5;
      canvas.drawPath(
        Path()
          ..moveTo(left - 14 * u * a, y + 11 * u * a)
          ..lineTo(right + 14 * u * a, y + 11 * u * a)
          ..lineTo(right + 14 * u * b, y + 11 * u * b)
          ..lineTo(left - 14 * u * b, y + 11 * u * b)
          ..close(),
        _fill(c),
      );
    }
  }

  void _picture(Canvas canvas, Rect r, double u) {
    final d = Dice(seed);
    final a = _quilts[d.next(_quilts.length)],
        b = _quilts[(d.next(_quilts.length - 1) + 2) % _quilts.length];
    canvas
      ..drawRect(r.inflate(1.6 * u), _fill(HouseColor.cream))
      ..drawRect(r, _fill(Color.lerp(a, HouseColor.cream, .55)!));
    canvas
      ..save()
      ..clipRect(r);
    switch (seed % 3) {
      case 0:
        canvas
          ..drawCircle(r.center - Offset(0, 1.5 * u), 4 * u, _fill(b))
          ..drawOval(
            Rect.fromCenter(
              center: r.bottomCenter + Offset(0, 2 * u),
              width: 24 * u,
              height: 12 * u,
            ),
            _fill(a),
          );
      case 1:
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTWH(
              r.left + (2 + i * 4) * u,
              r.bottom - (4 + (i * 5 % 7)) * u,
              2.6 * u,
              14 * u,
            ),
            _fill(i.isEven ? a : b),
          );
        }
      default:
        canvas
          ..drawCircle(r.bottomLeft, 11 * u, _fill(a))
          ..drawCircle(r.topRight, 6 * u, _fill(b));
    }
    canvas.restore();
  }

  void _bunk(Canvas canvas, Rect o, double u) {
    final wide = o.width * .29,
        x = o.left,
        post = _in(const Color(0xFF23857E)),
        dark = _in(const Color(0xFF17635F));
    final foot = layout.floor + 7 * u;
    final d = Dice(seed + 9);
    final first = d.next(_quilts.length);
    void bed(double y, Color quilt, {bool made = true}) {
      canvas
        ..drawRect(Rect.fromLTRB(x, y, x + wide, y + 3.4 * u), _p..color = post)
        ..drawRect(Rect.fromLTRB(x, y + 3.4 * u, x + wide, y + 4.6 * u), _p..color = dark)
        ..drawRRect(
          RRect.fromLTRBR(x - 4, y - 5 * u, x + wide - 1.6 * u, y, Radius.circular(2 * u)),
          _fill(HouseColor.cream),
        );
      if (!made) return;
      canvas
        ..drawRRect(
          RRect.fromLTRBR(x - 4, y - 6.4 * u, x + wide * .82, y + 1.4 * u, Radius.circular(2 * u)),
          _fill(quilt),
        )
        ..drawRect(
          Rect.fromLTRB(x, y - 3 * u, x + wide * .82, y - 1.8 * u),
          _fill(Color.lerp(quilt, HouseColor.cream, .5)!),
        );
    }

    final high = foot - 47 * u, low = foot - 13 * u;
    bed(high, _quilts[first], made: beds > 1);
    bed(low, _quilts[(first + 1) % _quilts.length]);
    canvas
      ..drawRect(
        Rect.fromLTRB(x + wide - 1.4 * u, high - 12 * u, x + wide + 1.4 * u, foot),
        _p..color = post,
      )
      ..drawRect(
        Rect.fromLTRB(x + wide - 8.4 * u, high - 12 * u, x + wide - 6.4 * u, foot),
        _p..color = dark,
      );
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTRB(
          x + wide - 8 * u,
          high - 8 * u + i * 10 * u,
          x + wide,
          high - 6.6 * u + i * 10 * u,
        ),
        _p..color = post,
      );
    }
  }

  void _desk(Canvas canvas, Rect o, double u) {
    final left = o.right - o.width * .27, top = layout.floor - 17 * u, foot = layout.floor + 6 * u;
    canvas
      ..drawRect(
        Rect.fromLTRB(left + 2 * u, top, left + 4.4 * u, foot),
        _fill(const Color(0xFF74402A)),
      )
      ..drawRect(
        Rect.fromLTRB(o.right - 17 * u, top, o.right, foot - 2 * u),
        _fill(const Color(0xFF9A5B36)),
      )
      ..drawRect(
        Rect.fromLTRB(o.right - 15 * u, top + 6 * u, o.right, top + 7.2 * u),
        _fill(const Color(0xFF74402A)),
      )
      ..drawRect(
        Rect.fromLTRB(left, top - 2.6 * u, o.right, top + .6 * u),
        _fill(const Color(0xFFBE7A4B)),
      );
    // Books and the desk lamp.
    var x = left + 3 * u;
    for (final (i, h) in const [10.0, 12.5, 9.0].indexed) {
      canvas.drawRect(
        Rect.fromLTWH(x, top - (2.6 + h) * u, 3 * u, h * u),
        _fill(_quilts[(seed + i * 2) % _quilts.length]),
      );
      x += 3.4 * u;
    }
    final lamp = Offset(o.right - 9 * u, top - 2.6 * u);
    if (lit) {
      canvas.drawCircle(
        lamp - Offset(0, 13 * u),
        22 * u,
        Paint()
          ..shader = ui.Gradient.radial(lamp - Offset(0, 13 * u), 22 * u, [
            const Color(0xAAFFF0B8),
            const Color(0x00FFF0B8),
          ]),
      );
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(lamp.dx - .7 * u, lamp.dy - 13 * u, lamp.dx + .7 * u, lamp.dy),
        _fill(const Color(0xFF3B3548)),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          lamp.dx - 4 * u,
          lamp.dy - 1.4 * u,
          lamp.dx + 4 * u,
          lamp.dy,
          Radius.circular(u),
        ),
        _fill(const Color(0xFF3B3548)),
      )
      ..drawPath(
        Path()
          ..moveTo(lamp.dx - 3 * u, lamp.dy - 20 * u)
          ..lineTo(lamp.dx + 3 * u, lamp.dy - 20 * u)
          ..lineTo(lamp.dx + 7 * u, lamp.dy - 12 * u)
          ..lineTo(lamp.dx - 7 * u, lamp.dy - 12 * u)
          ..close(),
        _fill(const Color(0xFFE0452A)),
      );
  }

  void _fan(Canvas canvas, Offset at, double u) {
    final t = lit ? time.value * 5 : .6;
    final hub = at + Offset(0, 10 * u);
    canvas.drawRect(
      Rect.fromLTRB(hub.dx - .7 * u, at.dy, hub.dx + .7 * u, hub.dy),
      _fill(const Color(0xFF6B5C6E)),
    );
    for (var i = 0; i < 3; i++) {
      final a = t + i * 2 * math.pi / 3;
      final reach = math.cos(a) * 21 * u, near = math.sin(a);
      canvas.drawPath(
        Path()
          ..moveTo(hub.dx, hub.dy - 1.1 * u)
          ..lineTo(hub.dx + reach, hub.dy - (1.4 - near * 1.6) * u)
          ..lineTo(hub.dx + reach, hub.dy + (1.4 + near * 1.6) * u)
          ..lineTo(hub.dx, hub.dy + 1.1 * u)
          ..close(),
        _fill(near > 0 ? const Color(0xFFF3E7D6) : const Color(0xFFD9C7B4)),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: hub, width: 8 * u, height: 4.4 * u),
        Radius.circular(2 * u),
      ),
      _fill(const Color(0xFF6B5C6E)),
    );
  }

  void _shutter(Canvas canvas, Rect o, bool left) {
    final wide = layout.size.width * .17;
    final r = left
        ? Rect.fromLTRB(o.left - 7 - wide, o.top - 4, o.left - 7, o.bottom + 4)
        : Rect.fromLTRB(o.right + 7, o.top - 4, o.right + 7 + wide, o.bottom + 4);
    canvas
      ..drawRect(
        r.shift(Offset(left ? -3 : 3, 5)),
        _p..color = tone.on(HouseColor.shade).withValues(alpha: .2),
      )
      ..drawRect(r, _out(HouseColor.shutter));
    final face = Rect.fromLTRB(
      r.left + wide * .16,
      r.top + 10,
      r.right - wide * .16,
      r.bottom - 10,
    );
    final n = (face.height / 11).floor();
    for (var i = 0; i < n; i++) {
      final y = face.top + face.height * i / n;
      canvas.drawRect(
        Rect.fromLTRB(face.left, y, face.right, y + face.height / n * .46),
        _out(HouseColor.shutterDark),
      );
    }
  }

  @override
  bool shouldRepaint(RoomPainter old) =>
      old.layout != layout ||
      old.tone != tone ||
      old.lit != lit ||
      old.seed != seed ||
      old.beds != beds;
}

/// Paints what is in front of the people: curtains, the sill and the railing.
class RailPainter extends CustomPainter {
  RailPainter({required this.layout, required this.tone, required this.time})
    : super(repaint: time);
  final RoomLayout layout;
  final SkyTone tone;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final o = layout.opening;
    final p = Paint();
    canvas
      ..save()
      ..clipRect(o);
    for (final s in const [1.0, -1.0]) {
      final x = s > 0 ? o.left : o.right;
      final blow = math.sin(time.value * .8 + s) * 5;
      final wide = o.width * .13;
      for (var i = 0; i < 3; i++) {
        final a = wide * i / 3, b = wide * (i + 1) / 3 + 1;
        canvas.drawPath(
          Path()
            ..moveTo(x + s * a, o.top)
            ..lineTo(x + s * b, o.top)
            ..quadraticBezierTo(
              x + s * b,
              o.center.dy,
              x + s * (b * .8 + blow * b / wide),
              o.bottom,
            )
            ..lineTo(x + s * (a * .8 + blow * a / wide), o.bottom)
            ..quadraticBezierTo(x + s * a, o.center.dy, x + s * a, o.top)
            ..close(),
          p
            ..color = Color.lerp(
              i.isEven ? const Color(0xFFD6402A) : const Color(0xFFB83220),
              const Color(0xFF1B1440),
              tone.night * .2,
            )!,
        );
      }
    }
    canvas.restore();
    final iron = tone.on(const Color(0xFF17423F));
    final top = o.bottom - o.height * .15;
    canvas.drawRRect(
      RRect.fromLTRBR(o.left - 12, top, o.right + 12, top + 5, const Radius.circular(2.5)),
      p..color = iron,
    );
    for (var x = o.left - 6; x < o.right + 10; x += 17) {
      canvas.drawRect(Rect.fromLTWH(x, top, 2.6, o.bottom - top + 6), p);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(-2, o.bottom + 6, size.width + 2, o.bottom + 17),
        p..color = tone.on(HouseColor.cream),
      )
      ..drawRect(
        Rect.fromLTRB(-2, o.bottom + 17, size.width + 2, o.bottom + 22),
        p..color = tone.on(HouseColor.shade).withValues(alpha: .18),
      );
  }

  @override
  bool shouldRepaint(RailPainter old) => old.layout != layout || old.tone != tone;
}
