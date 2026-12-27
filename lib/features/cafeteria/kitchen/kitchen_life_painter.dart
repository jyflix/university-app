import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../orders.dart';
import 'idle_art.dart';
import 'kitchen_layout.dart';
import 'kitchen_light.dart';
import 'kitchen_world.dart';
import 'stove_art.dart';
import 'taking_hands.dart';
import 'ticket.dart';
import 'ticket_art.dart';

/// Pictures of the dishes. Each is recorded once and then drawn again, so plates
/// of food cost next to nothing per frame.
class PlateSheet {
  final _plates = <String, ui.Picture>{};

  ui.Picture of(String dishId) => _plates.putIfAbsent(dishId, () {
    final recorder = ui.PictureRecorder();
    paintDish(Canvas(recorder), dishId, Offset.zero, 50);
    return recorder.endRecording();
  });

  void dispose() {
    for (final p in _plates.values) {
      p.dispose();
    }
  }
}

/// What the kitchen needs to know about an order to draw it: the words on the
/// ticket, the ids of its dishes, whether it has cooked for long enough, and the
/// face of the customer.
typedef TicketLook = ({TicketWords words, List<String> dishes, bool done, Face of});

/// Everything in the kitchen that moves: flames, pans, plates, the bell and
/// the tickets.
class KitchenLifePainter extends CustomPainter {
  KitchenLifePainter({
    required this.world,
    required this.layout,
    required this.light,
    required this.look,
    required this.ink,
    required this.plates,
    required this.served,
    required this.hint,
    required this.time,
  }) : super(repaint: Listenable.merge([world, time]));
  final KitchenWorld world;
  final KitchenLayout layout;
  final KitchenLight light;
  final Map<String, TicketLook> look;
  final TicketInk ink;
  final PlateSheet plates;
  final int served;

  /// Whether arrows under the oldest ticket show that it can be pulled down.
  final bool hint;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    _cooking(canvas, t);
    paintTowel(
      canvas,
      Offset(size.width * .44, layout.rail),
      layout.ticket.height * .92,
      world.idle,
      t,
      light,
    );
    final hanging = [
      for (final t in world.tickets)
        if (t.hangs && t != world.held) t,
    ]..sort((a, b) => oldestFirst(b.order, a.order));
    for (final h in hanging) {
      _ticket(canvas, h, t);
    }
    _sign(canvas, world.signs.left, right: false);
    _sign(canvas, world.signs.right, right: true);
    if (hint && hanging.isNotEmpty && world.held == null) _hint(canvas, hanging.last, t);
    _warmth(canvas, t);
    for (final s in world.tickets) {
      if (s.at == OrderStatus.cooking && s.landed && s != world.held) _ticket(canvas, s, t);
    }
    final bellSize = ((size.height - layout.counter) / 56).clamp(.76, 1.1);
    paintSpike(canvas, layout.spike, served, light, size: bellSize);
    _served(canvas, t);
    paintBell(canvas, layout.bell, world.rang, light, size: bellSize);
    for (final f in world.tickets) {
      if (f.goes) {
        _leaving(canvas, f, size);
      } else if (f == world.held || (!f.landed && !f.hangs)) {
        _ticket(canvas, f, t, lift: 1);
      }
    }
  }

  TicketLook? _of(Ticket t) => look[t.order.id];

  void _ticket(Canvas canvas, Ticket k, double t, {double lift = 0}) {
    final l = _of(k);
    if (l == null) return;
    final hung = k.hangs;
    // Warm air from the stove keeps the paper moving a little.
    final draught = hung
        ? math.sin(t * 1.25 + k.order.token * 1.7) * .014 + math.sin(t * 2.7 + k.order.token) * .006
        : 0.0;
    if (hung && k == world.held && !k.loose) {
      canvas.drawLine(
        Offset(k.p.dx, layout.rail),
        k.p,
        Paint()
          ..strokeWidth = 2.4
          ..color = light.on(KitchenLight.steelDeep),
      );
    }
    paintTicket(
      canvas,
      l.words,
      ink,
      light,
      anchor: k.p,
      angle: k.angle + draught,
      full: layout.ticket,
      stub: layout.stub,
      whole: k.whole,
      lift: lift,
      clip: hung && !k.loose,
      bend: (-k.spin * 1.1).clamp(-6, 6),
    );
  }

  /// An enamel sign: how many more hang beyond this end of the rail.
  void _sign(Canvas canvas, RailSign sign, {required bool right}) {
    if (sign.out == 0) return;
    final way = right ? 1.0 : -1.0;
    final box = layout
        .sign(right: right)
        .shift(Offset(way * 80 * (1 - Moves.ease.transform(sign.out)), 0));
    final plate = RRect.fromRectAndRadius(box, const Radius.circular(6));
    final text = ink.of(
      '${sign.count} more',
      T.style(12.5, 720, width: 82, height: 1).tint(Hues.slipInk),
    );
    final tip = Offset(right ? box.right - 10 : box.left + 10, box.center.dy);
    canvas
      ..drawRRect(plate.shift(const Offset(1, 2.5)), Paint()..color = const Color(0x44120D24))
      ..drawRRect(plate, Paint()..color = light.paper(KitchenLight.cream))
      ..drawRRect(
        plate.deflate(2.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = light.hoodDeep,
      )
      ..drawPath(
        Path()
          ..moveTo(tip.dx - way * 4, tip.dy - 4)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - way * 4, tip.dy + 4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Hues.slipInk,
      );
    text.paint(
      canvas,
      Offset(box.center.dx - way * 6 - text.width / 2, box.center.dy - text.height / 2),
    );
  }

  void _cooking(Canvas canvas, double t) {
    final n = world.burners, w = layout.panWidth(n), h = layout.panHeight;
    for (var i = 0; i < n; i++) {
      final at = Offset(layout.burner(i, n), layout.stove), lit = world.lit(i, stove: true);
      final heat = world.tickets.fold(
        0.0,
        (most, k) => k.burner == i ? math.max(most, k.heat) : most,
      );
      final glow = math.max(.7 * lit, .3 * heat);
      if (glow > .02) {
        final round = Rect.fromCircle(center: at - const Offset(0, 14), radius: w * .8);
        canvas.drawOval(
          round,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFC766).withValues(alpha: glow),
                const Color(0x00FFC766),
              ],
            ).createShader(round),
        );
      }
      paintBurner(canvas, at, w, light);
      // The gas is already lit while the held ticket hangs over this burner.
      if (heat == 0) paintFlames(canvas, at - const Offset(0, 5), w, h * .4, lit, t);
    }
    final knob = Paint()..color = light.on(KitchenLight.cream),
        mark = Paint()
          ..strokeWidth = 1.8
          ..color = light.on(KitchenLight.iron);
    final y = (layout.stove + layout.counter) / 2;
    for (var i = 0; i + 1 < n; i++) {
      final c = Offset((layout.burner(i, n) + layout.burner(i + 1, n)) / 2, y);
      final on = world.tickets.any((k) => k.burner == i && k.heat > .5);
      canvas
        ..drawCircle(c, 5, knob)
        ..drawLine(c, c + (on ? const Offset(3.4, -3.4) : const Offset(0, -4.8)), mark);
    }
    for (final k in world.tickets) {
      final l = _of(k);
      if (k.pan < .02 || l == null) continue;
      final at = Offset(layout.burner(k.burner, n), layout.stove);
      paintVessel(
        canvas,
        l.dishes.first,
        at,
        w,
        h,
        light,
        t: t + k.order.token,
        there: k.pan,
        heat: k.heat,
        knock: k.at == OrderStatus.cooking ? k.knock : 0,
        done: l.done,
      );
      if (vesselOf(l.dishes.first) != Vessel.jug) {
        paintCurls(
          canvas,
          at - Offset(0, h + 10),
          t + k.order.token,
          h * (l.done ? 2.1 : 1.6),
          k.heat,
          alpha: l.done ? .85 : .5,
        );
      }
    }
  }

  /// Steam off the plates. It rises behind the stubs on the stove, so their
  /// numbers stay clean.
  void _warmth(Canvas canvas, double t) {
    final n = world.places;
    for (final k in world.tickets) {
      if (k.plate < .02 || k.goes) continue;
      paintCurls(
        canvas,
        Offset(
          layout.place(k.place, n),
          layout.counter + layout.plateDrop(n) - layout.plate(n) * .8,
        ),
        t + k.order.token * 3,
        30,
        k.plate * .8,
      );
    }
  }

  void _served(Canvas canvas, double t) {
    final n = world.places, r = layout.plate(n);
    for (var i = 0; i < n; i++) {
      final lit = world.lit(i, stove: false);
      if (lit == 0) continue;
      // A ring on the counter where the held ticket would put its plate.
      final c = Offset(layout.place(i, n), layout.counter + layout.plateDrop(n));
      canvas
        ..drawCircle(
          c,
          r * (.8 + .2 * lit),
          Paint()..color = KitchenLight.cream.withValues(alpha: .75 * lit),
        )
        ..drawCircle(
          c,
          r * (.8 + .2 * lit),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = light.hood.withValues(alpha: lit),
        );
    }
    for (final k in world.tickets) {
      final l = _of(k);
      if (k.plate < .02 || l == null) continue;
      // The customer takes the plate: two hands come up, lift it, and it is gone.
      final up = Curves.easeOutCubic.transform((k.leaving / .3).clamp(0, 1)),
          lift = Curves.easeInOut.transform(((k.leaving - .26) / .24).clamp(0, 1));
      final gone = Curves.easeInCubic.transform(((k.leaving - .46) / .54).clamp(0, 1));
      final c = Offset(
        layout.place(k.place, n) - (l.dishes.length > 1 ? r * .1 : 0),
        layout.counter +
            layout.plateDrop(n) -
            lift * r * .6 +
            gone * r * 6 -
            math.sin(k.knock * math.pi) * 5,
      );
      final s = k.plate * (1 + .08 * lift + .3 * gone);
      if (l.dishes.length > 1) {
        _plate(canvas, l.dishes[1], c + Offset(-r * .85, -r * .34), r * .72 * s);
      }
      if (k.goes) paintTakingHands(canvas, c, r * s, l.of, light, up: up, over: false);
      _plate(canvas, l.dishes.first, c, r * s);
      if (k.goes) paintTakingHands(canvas, c, r * s, l.of, light, up: up, over: true);
      if (k.landed && !k.goes && k != world.held) _ticket(canvas, k, t);
    }
  }

  void _plate(Canvas canvas, String dish, Offset c, double r) => canvas
    ..drawOval(
      Rect.fromCenter(center: c + Offset(2, r * .86), width: r * 1.9, height: r * .34),
      Paint()..color = const Color(0x33120D24),
    )
    ..save()
    ..translate(c.dx, c.dy)
    ..scale(r / 50)
    ..drawPicture(plates.of(dish))
    ..restore();

  /// Collected: the stub tears, one half goes with the food and the other onto
  /// the spike. Cancelled: the whole ticket drops behind the counter.
  void _leaving(Canvas canvas, Ticket k, Size size) {
    final l = _of(k);
    if (l == null) return;
    final t = k.leaving;
    if (k.at == OrderStatus.cancelled) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(0, 0, size.width, layout.counter));
      paintTicket(
        canvas,
        l.words,
        ink,
        light,
        anchor: k.p + Offset(math.sin(t * 7) * 16, t * t * size.height * .8),
        angle: k.angle + math.sin(t * 5) * .6,
        full: layout.ticket,
        stub: layout.stub,
        clip: false,
      );
      canvas.restore();
      return;
    }
    final part = Curves.easeOut.transform((t * 3.2).clamp(0, 1));
    final fly = Curves.easeInOutCubic.transform(((t - .22) / .78).clamp(0, 1));
    final s = layout.stub;
    void half(bool upper) {
      final to = upper
          ? Offset.lerp(k.p, layout.spike - const Offset(0, 40), fly)! -
                Offset(0, math.sin(fly * math.pi) * 34 + part * 5)
          : k.p + Offset(part * 3, part * 5 + fly * 96);
      canvas
        ..save()
        ..translate(to.dx, to.dy)
        ..rotate((upper ? -.1 : .16) * part + (upper ? fly * 1.6 : 0));
      final edge = Path()..moveTo(-s.width, s.height * .5);
      for (var i = 0; i <= 10; i++) {
        edge.lineTo(-s.width / 2 + s.width * i / 10, s.height * (i.isEven ? .46 : .54));
      }
      edge
        ..lineTo(s.width, s.height * .5)
        ..lineTo(s.width, upper ? -9 : s.height + 9)
        ..lineTo(-s.width, upper ? -9 : s.height + 9)
        ..close();
      canvas.clipPath(edge);
      paintTicket(
        canvas,
        l.words,
        ink,
        light,
        anchor: Offset.zero,
        angle: 0,
        full: layout.ticket,
        stub: s,
        whole: 0,
        clip: false,
      );
      canvas.restore();
    }

    half(false);
    if (fly < 1) half(true);
  }

  void _hint(Canvas canvas, Ticket k, double t) {
    final run = t * .55 % 1;
    final from = k.p + Offset(0, layout.ticket.height + 7);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 2; i++) {
      final life = (run + i * .5) % 1;
      final c = from + Offset(0, life * 20);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - 8, c.dy - 4)
          ..lineTo(c.dx, c.dy + 3)
          ..lineTo(c.dx + 8, c.dy - 4),
        p..color = KitchenLight.cream.withValues(alpha: math.sin(life * math.pi)),
      );
    }
  }

  @override
  bool shouldRepaint(KitchenLifePainter old) =>
      old.layout != layout ||
      old.light != light ||
      old.look != look ||
      old.served != served ||
      old.hint != hint;
}
