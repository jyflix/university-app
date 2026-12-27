import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'figure_sheet.dart';
import 'house_layout.dart';
import 'house_look.dart';
import 'house_motion.dart';
import 'house_painter.dart';

/// The forty windows: the room behind each, whoever stands there, shutters,
/// and the notes that hang outside.
class WindowPainter extends CustomPainter {
  WindowPainter({
    required this.layout,
    required this.tone,
    required this.motion,
    required this.sheet,
    required this.waiting,
    this.warden,
    this.near,
    this.lean,
  }) : super(repaint: lean == null ? motion : Listenable.merge([motion, lean]));
  final HouseLayout layout;
  final SkyTone tone;
  final HouseMotion motion;
  final FigureSheet? sheet;

  /// How far the house has changed to roll call, from 0 to 1. Closed shutters
  /// are grey-blue then, because their rooms are still to be checked.
  final double waiting;

  /// The number of the room the camera goes up to, or null. The people in it
  /// and next door are drawn in full instead of copied from [sheet], because
  /// they are about to be seen from close by.
  final String? near;

  /// How far the camera has come to the room [near], from 0 to 1. Its people
  /// step back into the room meanwhile.
  final Animation<double>? lean;

  /// Whoever walks the stairs during roll call.
  final Person? warden;

  final _p = Paint();
  final _figure = Paint()..filterQuality = FilterQuality.medium;

  static final _halo = ui.Gradient.radial(
    Offset.zero,
    1,
    [
      HouseColor.lamp.withValues(alpha: .46),
      HouseColor.lamp.withValues(alpha: .13),
      HouseColor.lamp.withValues(alpha: 0),
    ],
    [0, .45, 1],
  );
  static final _amber = ui.Gradient.radial(
    Offset.zero,
    1,
    [const Color(0xE6FF9A2E), const Color(0x44FF9A2E), const Color(0x00FF9A2E)],
    [0, .4, 1],
  );

  /// How much the lamps in the rooms can be seen: from 0 by day to 1 at night.
  double get _dusk => ((tone.night - .06) / .5).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    if (motion.rooms.length != motion.sights.length) return;
    final l = layout;
    if (_dusk > 0) {
      for (final (i, r) in motion.rooms.indexed) {
        final s = motion.sights[i];
        final k = r.lit * _dusk * (.3 + .7 * r.open.clamp(0, 1));
        if (k > .02) {
          _light(
            canvas,
            l.window(s.floor, s.index).center,
            l.pitch * .92,
            l.windowTall * .5 + l.pitch * .62,
            _halo,
            k,
          );
        }
      }
    }
    for (final (i, r) in motion.rooms.indexed) {
      _window(canvas, motion.sights[i], r);
    }
    if (warden != null && sheet != null) _climber(canvas);
  }

  void _light(Canvas canvas, Offset at, double wide, double tall, ui.Shader shader, double alpha) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(wide, tall)
      ..drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = shader
          ..color = Color.fromRGBO(0, 0, 0, alpha),
      )
      ..restore();
  }

  void _window(Canvas canvas, RoomSight s, RoomMotion m) {
    final l = layout, w = l.window(s.floor, s.index);
    final line = math.max(1.5, l.pitch * .042);
    canvas.drawRect(w.inflate(line), _p..color = tone.on(HouseColor.cream));
    if (m.open > .02) _room(canvas, w, s, m);
    if (m.open < .98) _shut(canvas, w, m.open);
    _leaves(canvas, w, m.open);
    _rail(canvas, w);
    if (s.job) _jobCard(canvas, w);
    if (m.slip > .01) _slip(canvas, w, s, m.slip);
    if (m.lamp > .01) _lantern(canvas, w, m.lamp);
  }

  void _room(Canvas canvas, Rect w, RoomSight s, RoomMotion m) {
    final lit = m.lit, dusk = _dusk;
    canvas
      ..save()
      ..clipRect(w);
    // By day you look into an apricot room. At night the lamp makes it gold.
    final day = Color.lerp(const Color(0xFFFFDDAE), HouseColor.shade, .14)!;
    final dim = Color.lerp(tone.on(const Color(0xFF7FA6B8)), const Color(0xFF2E3F78), dusk * .55)!;
    final wall = Color.lerp(dim, Color.lerp(day, const Color(0xFFFFD489), dusk), lit)!;
    final low = Color.lerp(
      Color.lerp(dim, HouseColor.shade, .2),
      Color.lerp(const Color(0xFFDD9A68), const Color(0xFFF3A95C), dusk),
      lit,
    )!;
    canvas
      ..drawRect(w, _p..color = wall)
      ..drawRect(Rect.fromLTRB(w.left, w.top + w.height * .62, w.right, w.bottom), _p..color = low);
    if (lit > .05) {
      final bulb = Offset(w.center.dx, w.top + math.min(5, w.height * .1));
      canvas.drawCircle(
        bulb,
        w.width * .34,
        _p..color = const Color(0xFFFFF6D8).withValues(alpha: lit * (.25 + .4 * dusk)),
      );
    }
    // The end of the bunk, as in every room here.
    final post = Color.lerp(Color.lerp(dim, HouseColor.shade, .34), const Color(0xFF23857E), lit)!;
    final bed = w.width * .3;
    canvas
      ..drawRect(
        Rect.fromLTRB(w.left, w.top + w.height * .4, w.left + bed, w.top + w.height * .46),
        _p..color = post,
      )
      ..drawRect(
        Rect.fromLTRB(w.left + bed - 1, w.top + w.height * .24, w.left + bed + .8, w.bottom),
        _p..color = post,
      );
    final here = s.people.length;
    if (sheet != null) {
      final tall = layout.person;
      for (final (i, p) in s.people.indexed) {
        final up = m.up(i);
        if (up < .02) continue;
        final alone = here < 2 || (s.seen.where((x) => x).length == 1 && s.seen[i]);
        final x = alone ? w.center.dx : w.left + w.width * (i == 0 ? .29 : .73);
        final top = math.max(w.top + w.height * .1 + (i.isOdd ? 1.6 : 0), w.bottom - tall * .97);
        final rise = (1 - up) * (w.bottom - top) - m.hop * w.width * .22;
        if (_beside(s.no)) {
          final back = s.no == near ? Curves.easeInOut.transform(lean?.value ?? 0) : 0.0;
          final high = ui.lerpDouble(tall, w.height * .74, back)!;
          canvas
            ..save()
            ..translate(
              ui.lerpDouble(x, alone ? w.center.dx : w.left + w.width * (i == 0 ? .4 : .64), back)!,
              ui.lerpDouble(top + rise + tall, w.bottom - w.height * .06, back)!,
            )
            // Drawn large and made small, so that no detail is left out.
            ..scale(high / 160);
          paintFigure(canvas, Offset.zero, 160, p.face);
          canvas.restore();
        } else {
          sheet!.paint(canvas, p, Offset(x, top + rise), tall, _figure);
        }
      }
    }
    // Red curtains, drawn back.
    final cloth = Color.lerp(Color.lerp(dim, HouseColor.shade, .45), const Color(0xFFD6402A), lit)!;
    final fold = w.width * .13;
    canvas
      ..drawPath(
        Path()
          ..moveTo(w.left, w.top)
          ..lineTo(w.left + fold * 1.7, w.top)
          ..quadraticBezierTo(
            w.left + fold * 1.2,
            w.top + w.height * .4,
            w.left + fold * .4,
            w.top + w.height * .62,
          )
          ..lineTo(w.left, w.top + w.height * .62)
          ..close(),
        _p..color = cloth,
      )
      ..drawPath(
        Path()
          ..moveTo(w.right, w.top)
          ..lineTo(w.right - fold * 1.7, w.top)
          ..quadraticBezierTo(
            w.right - fold * 1.2,
            w.top + w.height * .4,
            w.right - fold * .4,
            w.top + w.height * .62,
          )
          ..lineTo(w.right, w.top + w.height * .62)
          ..close(),
        _p..color = cloth,
      );
    // The sky reflected in the window of a room without light.
    if (lit < .95) {
      canvas.drawPath(
        Path()
          ..moveTo(w.left + w.width * .5, w.top)
          ..lineTo(w.left + w.width * .82, w.top)
          ..lineTo(w.left + w.width * .4, w.bottom)
          ..lineTo(w.left + w.width * .08, w.bottom)
          ..close(),
        _p..color = tone.low.withValues(alpha: .26 * (1 - lit)),
      );
    }
    canvas.restore();
  }

  Color get _wood => tone.on(Color.lerp(HouseColor.shutter, const Color(0xFF56718F), waiting)!);
  Color get _woodDark =>
      tone.on(Color.lerp(HouseColor.shutterDark, const Color(0xFF3D5473), waiting)!);

  /// The darkness in a window, which goes as the shutters [open].
  void _shut(Canvas canvas, Rect w, double open) => canvas.drawRect(
    w,
    _p..color = tone.on(const Color(0xFF1B2A3C)).withValues(alpha: (1 - open).clamp(0, 1)),
  );

  /// Two leaves on hinges. They swing towards you, past the frame, and come to
  /// rest nearly flat against the wall.
  void _leaves(Canvas canvas, Rect w, double open) {
    final turn = open * 2.28;
    final reach = w.width / 2 * math.cos(turn), near = math.sin(turn).abs() * w.height * .05;
    for (final s in const [1.0, -1.0]) {
      final hinge = s > 0 ? w.left : w.right;
      final edge = hinge + s * reach;
      if ((edge - hinge).abs() < .6) continue;
      Offset at(double x, double y) => Offset(
        hinge + (edge - hinge) * x,
        ui.lerpDouble(w.top - near * x, w.bottom + near * x, y)!,
      );
      Path plank(double x0, double x1, double y0, double y1) =>
          Path()..addPolygon([at(x0, y0), at(x1, y0), at(x1, y1), at(x0, y1)], true);
      canvas.drawPath(
        plank(0, 1, 0, 1),
        _p..color = turn > math.pi / 2 ? _wood : Color.lerp(_wood, _woodDark, math.sin(turn) * .5)!,
      );
      final slats = w.height > 40 ? 9 : 4;
      final dark = _p..color = _woodDark;
      for (var i = 0; i < slats; i++) {
        final y = .1 + .8 * i / slats;
        canvas.drawPath(plank(.18, .84, y, y + .4 / slats), dark);
      }
    }
  }

  void _rail(Canvas canvas, Rect w) {
    final tall = math.min(w.height * .2, 17.0);
    final bar = Paint()
      ..strokeWidth = math.max(1, w.width * .045)
      ..strokeCap = StrokeCap.round
      ..color = tone.on(const Color(0xFF17423F));
    final top = w.bottom - tall;
    canvas.drawLine(
      Offset(w.left - 2, top),
      Offset(w.right + 2, top),
      bar..strokeWidth = math.max(1.4, w.width * .06),
    );
    bar.strokeWidth = math.max(.8, w.width * .035);
    final n = w.width > 26 ? 7 : 6;
    for (var i = 0; i <= n; i++) {
      final x = w.left - 1 + (w.width + 2) * i / n;
      canvas.drawLine(Offset(x, top), Offset(x, w.bottom + 1), bar);
    }
  }

  /// The outpasses of a room on their nail. When somebody is late they have a
  /// red edge.
  void _slip(Canvas canvas, Rect w, RoomSight s, double t) {
    final wide = math.max(8.5, w.width * .4), tall = wide * 1.24;
    for (var i = s.slips - 1; i >= 0; i--) {
      canvas
        ..save()
        ..translate(
          w.right - wide * .28 - i * wide * .42,
          w.top + math.max(3, w.height * .16) + i * 2.0,
        )
        ..rotate(.1 - i * .22)
        ..scale(t);
      final page = Rect.fromLTWH(-wide / 2, 0, wide, tall);
      canvas
        ..drawRect(
          page.shift(const Offset(.8, 1.4)),
          _p..color = HouseColor.shade.withValues(alpha: .3),
        )
        ..drawRect(page, _p..color = tone.on(Paper.canary.day, .55))
        ..drawRect(
          Rect.fromLTWH(page.left + wide * .18, tall * .34, wide * .64, 1.1),
          _p..color = tone.on(const Color(0xFF8A6A10), .5),
        )
        ..drawRect(Rect.fromLTWH(page.left + wide * .18, tall * .55, wide * .46, 1.1), _p)
        ..drawCircle(Offset(0, tall * .1), 1.3, _p..color = tone.on(Hues.stampRed, .5))
        ..restore();
    }
  }

  void _lantern(Canvas canvas, Rect w, double t) {
    final at = Offset(w.left - 2.5, w.top + math.min(w.height * .4, 22));
    _light(canvas, at, layout.pitch * .7, layout.pitch * .7, _amber, t * (.55 + .45 * _dusk));
    canvas
      ..drawLine(
        at - const Offset(0, 6),
        at - const Offset(0, 3),
        Paint()
          ..strokeWidth = 1.2
          ..color = tone.on(const Color(0xFF2F2A3D)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 6.4, height: 7.6),
          const Radius.circular(2.2),
        ),
        _p..color = Color.lerp(const Color(0xFF6A5A4A), const Color(0xFFFFA21F), t)!,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 2.8, height: 4.4),
          const Radius.circular(1.4),
        ),
        _p..color = const Color(0xFFFFF3C9).withValues(alpha: t),
      );
  }

  /// The job card on the sill of a room where something needs repair.
  void _jobCard(Canvas canvas, Rect w) {
    canvas
      ..save()
      ..translate(w.left + w.width * .2, w.bottom - 1)
      ..rotate(-.08);
    const page = Rect.fromLTWH(-4.4, 1.6, 8.8, 7);
    canvas
      ..drawRect(
        page.shift(const Offset(.7, 1.2)),
        _p..color = HouseColor.shade.withValues(alpha: .3),
      )
      ..drawRect(page, _p..color = tone.on(Paper.buff.day, .5))
      ..drawRect(
        const Rect.fromLTWH(-2.6, 3.6, 5.2, 1),
        _p..color = tone.on(const Color(0xFF7C5B22), .5),
      )
      ..drawRect(const Rect.fromLTWH(-2.6, 5.6, 3.4, 1), _p)
      ..restore();
  }

  /// The warden on the stairs, with a torch.
  void _climber(Canvas canvas) {
    final l = layout;
    final floor = motion.climb;
    if (floor < .5) return;
    final tall = math.min(l.storey * .62, 74.0);
    final feet = Offset(
      l.stairs.center.dx - 1,
      floor < 2
          ? ui.lerpDouble(l.ground - 1, l.slab(2), floor - 1)!
          : l.top + (HostelStore.floors + 1 - floor) * l.storey,
    );
    final open = Path()..addRect(HousePainter.doorOf(l));
    for (var f = 2; f <= HostelStore.floors; f++) {
      open.addRect(HousePainter.landing(l, f));
    }
    final speed = motion.climbing.abs();
    final beam = math.max(0.0, 1 - speed * 1.4) * waiting;
    canvas
      ..save()
      ..clipPath(open);
    paintFigure(canvas, feet, tall, warden!.face, step: speed > .04 ? floor * 5 : 0, raise: .22);
    canvas.restore();
    if (beam > .02) {
      _light(canvas, feet - Offset(0, tall * .42), l.pitch * 1.1, l.storey * .5, _halo, beam * .55);
    }
  }

  /// Whether room [no] is the one the camera goes up to, or next to it. These
  /// come so close that their people are drawn in full instead of from the
  /// sheet.
  bool _beside(String no) {
    if (near == null) return false;
    final a = int.parse(near!), b = int.parse(no);
    return (a ~/ 100 - b ~/ 100).abs() <= 1 && (a % 100 - b % 100).abs() <= 1;
  }

  @override
  bool shouldRepaint(WindowPainter old) =>
      old.layout != layout ||
      old.tone != tone ||
      old.sheet != sheet ||
      old.waiting != waiting ||
      old.warden != warden ||
      old.near != near ||
      old.motion != motion;
}
