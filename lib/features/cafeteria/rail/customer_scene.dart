import 'dart:math' as math;

import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import '../kitchen/kitchen_room_painter.dart';
import '../kitchen/ticket_art.dart';

/// Where everything at the serving hatch stands.
@immutable
class HatchLayout {
  const HatchLayout(this.size, this.clear);
  final Size size;

  /// Where the headline ends.
  final double clear;

  /// Where the wall over the hatch ends. [counter] is where the steel counter
  /// begins.
  double get lintel => clear + 10;
  double get counter => size.height - (size.height < 360 ? 50 : 60);

  /// How tall the customer is. The counter hides them from the hips down.
  double get person => ((counter - lintel - (size.height < 360 ? 14 : 24)) / .68).clamp(96, 232);
  double get unit => person / 146;
  Offset get feet => Offset(size.width * .37, counter + person * .32);

  /// How far the customer reaches out for the stub.
  static const reach = .56;

  /// The middle of the stub once it is in their hand, and how wide it is there.
  ({Offset at, double wide}) get hand =>
      (at: feet + const Offset(69, -81) * unit, wide: _stub.width * unit);
  static final _stub = RRect.fromLTRBR(-6, -14, 48, 2, const Radius.circular(1.2));

  double get printer => math.min(size.width - 2 * Gap.page, 420);

  @override
  bool operator ==(Object other) =>
      other is HatchLayout && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}

/// The hatch from the cook's side: whoever has just paid waits in front of it,
/// and the printer on the counter feeds their token into the page below.
class CustomerScene extends StatefulWidget {
  const CustomerScene({
    super.key,
    required this.clear,
    required this.light,
    required this.face,
    required this.name,
    required this.token,
    required this.reaching,
    required this.given,
    required this.printing,
  });
  final double clear;
  final KitchenLight light;
  final Face face;
  final String name;
  final int token;

  /// Whether the customer puts out a hand for the stub. Once [given], they hold
  /// it.
  final bool reaching;
  final bool given;
  final bool printing;

  @override
  State<CustomerScene> createState() => CustomerSceneState();
}

/// Public, so that the token paper can ask where the customer's [hand] is.
class CustomerSceneState extends State<CustomerScene> {
  final _ink = TicketInk();
  HatchLayout? _layout;

  /// Where the stub goes, on the whole screen, and how wide it is there.
  ({Offset at, double wide}) get hand {
    final hand = _layout!.hand;
    return (at: (context.findRenderObject()! as RenderBox).localToGlobal(hand.at), wide: hand.wide);
  }

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  /// The stub, small, in their hand. Their thumb is beside the number.
  void _held(Canvas canvas) {
    final fill = Paint();
    canvas
      ..save()
      ..rotate(-.1)
      ..drawRRect(
        HatchLayout._stub.shift(const Offset(.6, 1.2)),
        fill..color = const Color(0x33101028),
      )
      ..drawRRect(HatchLayout._stub, fill..color = widget.light.paper(Paper.pink.day));
    final number = _ink.of('${widget.token}', T.figure.size(14).tint(Hues.slipInk));
    number.paint(canvas, Offset(6.5, -6 - number.height / 2));
    final d = Dice(widget.token);
    fill.color = Hues.slipInk;
    for (var x = 26.0; x < 45;) {
      final w = .6 + d.next(3) * .5;
      canvas.drawRect(Rect.fromLTWH(x, -10.5, w, 9), fill);
      x += w + .9;
    }
    canvas.restore();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final l = _layout = HatchLayout(box.biggest, widget.clear), light = widget.light;
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.hardEdge,
        children: [
          RepaintBoundary(child: CustomPaint(painter: _OutsidePainter(l, light))),
          SceneFigure(
            widget.face,
            at: l.feet,
            height: l.person,
            seed: widget.token,
            tone: light.dark || light.sky.night > .3 ? SkyTone.at(12, dim: .16) : null,
            raise: widget.reaching || widget.given ? HatchLayout.reach : 0,
            held: widget.given ? _held : null,
            label: widget.given
                ? '${widget.name} has the number'
                : '${widget.name} waits at the counter',
          ),
          RepaintBoundary(
            child: CustomPaint(painter: _CounterPainter(l, light, printing: widget.printing)),
          ),
        ],
      );
    },
  );
}

/// What the cook sees through the hatch, and the enamel wall over it.
class _OutsidePainter extends CustomPainter {
  _OutsidePainter(this.l, this.light);
  final HatchLayout l;
  final KitchenLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, tone = light.sky;
    final view = Rect.fromLTRB(0, l.lintel - 6, w, l.counter + 2);
    final room = view.height;
    canvas
      ..save()
      ..clipRect(view)
      ..drawRect(
        view,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone.top, tone.middle, tone.low],
          ).createShader(view),
      );
    if (tone.night > .5) {
      final star = Paint()..color = KitchenLight.cream.withValues(alpha: .8);
      final d = Dice(9);
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(
          Offset(d.unit() * w, view.top + d.unit() * room * .6),
          .7 + d.unit() * .8,
          star,
        );
      }
    } else {
      paintCloud(
        canvas,
        Offset(w * .62, view.top + room * .32),
        58,
        Colors.white.withValues(alpha: .8),
      );
      paintCloud(
        canvas,
        Offset(w * .08, view.top + room * .46),
        40,
        Colors.white.withValues(alpha: .6),
      );
    }
    paintHills(
      canvas,
      Size(w, l.counter + 60),
      tone,
      y: l.counter - room * .24,
      seed: 6,
      layers: 2,
    );
    final square = l.counter - 15;
    canvas.drawRect(
      Rect.fromLTRB(0, square, w, l.counter + 2),
      Paint()..color = tone.on(const Color(0xFFE4B98C)),
    );
    paintLamp(canvas, Offset(w * .11, square + 3), room * .62, tone);
    paintGulmohar(canvas, Offset(w * .87, square + 5), room * .84, tone, seed: 6);
    canvas.restore();
    paintEnamel(canvas, w, l.lintel - 6, light);
    // A striped cloth over the hatch.
    final n = (w / 27).round(), wide = w / n;
    for (var i = 0; i < n; i++) {
      final cloth = Path()
        ..moveTo(i * wide, l.lintel - 8)
        ..lineTo((i + 1) * wide, l.lintel - 8)
        ..lineTo((i + 1) * wide, l.lintel + 7)
        ..arcToPoint(Offset(i * wide, l.lintel + 7), radius: Radius.circular(wide / 2))
        ..close();
      canvas
        ..drawPath(cloth.shift(const Offset(0, 3)), Paint()..color = const Color(0x24101028))
        ..drawPath(
          cloth,
          Paint()..color = light.on(i.isEven ? const Color(0xFFD8301F) : KitchenLight.cream),
        );
    }
    canvas.drawRect(
      Rect.fromLTRB(0, l.lintel - 10, w, l.lintel - 6),
      Paint()..color = light.hoodDeep,
    );
  }

  @override
  bool shouldRepaint(_OutsidePainter old) => old.l != l || old.light != light;
}

/// The steel in front of the customer, and the printer on it.
class _CounterPainter extends CustomPainter {
  _CounterPainter(this.l, this.light, {required this.printing});
  final HatchLayout l;
  final KitchenLight light;
  final bool printing;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, y = l.counter;
    final fill = Paint();
    canvas
      ..drawRect(Rect.fromLTRB(0, y - 4, w, y), fill..color = const Color(0x3D0D0A1C))
      ..drawRect(Rect.fromLTRB(0, y, w, size.height), fill..color = light.on(KitchenLight.steel))
      ..drawRect(Rect.fromLTRB(0, y, w, y + 2.5), fill..color = light.on(KitchenLight.steelShine));
    fill.color = light.on(KitchenLight.steelShine).withValues(alpha: .6);
    for (final (x, wide) in [(.04, .1), (.17, .03), (.6, .12), (.76, .025)]) {
      canvas.drawPath(
        Path()
          ..moveTo(w * x + 14, y + 2.5)
          ..lineTo(w * (x + wide) + 14, y + 2.5)
          ..lineTo(w * (x + wide) - 8, size.height)
          ..lineTo(w * x - 8, size.height)
          ..close(),
        fill,
      );
    }
    _bottle(canvas, Offset(w * .075, y + 13), const Color(0xFFD8301F));
    _bottle(canvas, Offset(w * .075 + 21, y + 16), const Color(0xFF3F8A52));
    _tumblers(canvas, Offset(w * .925, y + 15));
    _printer(canvas, size);
  }

  /// A sauce bottle: ketchup, or the hot green one.
  void _bottle(Canvas canvas, Offset foot, Color sauce) {
    final body = Paint()..color = light.on(sauce),
        shade = Paint()..color = light.on(Color.lerp(sauce, const Color(0xFF2A1038), .28)!);
    canvas
      ..drawOval(
        Rect.fromCenter(center: foot + const Offset(2, 0), width: 22, height: 6),
        Paint()..color = const Color(0x33101028),
      )
      ..drawPath(
        Path()..addPolygon([
          foot + const Offset(-1.6, -47),
          foot + const Offset(1.6, -47),
          foot + const Offset(4.4, -34),
          foot + const Offset(-4.4, -34),
        ], true),
        body,
      )
      ..drawRRect(
        RRect.fromLTRBR(foot.dx - 8, foot.dy - 35, foot.dx + 8, foot.dy, const Radius.circular(4)),
        body,
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          foot.dx + 3,
          foot.dy - 35,
          foot.dx + 8,
          foot.dy,
          topRight: const Radius.circular(4),
          bottomRight: const Radius.circular(4),
        ),
        shade,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          foot.dx - 8,
          foot.dy - 23,
          foot.dx + 8,
          foot.dy - 11,
          const Radius.circular(1),
        ),
        Paint()..color = light.on(KitchenLight.cream),
      );
  }

  /// Steel tumblers, one in the other.
  void _tumblers(Canvas canvas, Offset foot) {
    canvas.drawOval(
      Rect.fromCenter(center: foot + const Offset(2, 0), width: 26, height: 7),
      Paint()..color = const Color(0x33101028),
    );
    for (var i = 0; i < 4; i++) {
      final y = foot.dy - i * 8.5;
      canvas
        ..drawPath(
          Path()..addPolygon([
            Offset(foot.dx - 11, y - 25),
            Offset(foot.dx + 11, y - 25),
            Offset(foot.dx + 8.6, y),
            Offset(foot.dx - 8.6, y),
          ], true),
          Paint()..color = light.on(KitchenLight.steelMid),
        )
        ..drawPath(
          Path()..addPolygon([
            Offset(foot.dx - 8, y - 25),
            Offset(foot.dx - 3, y - 25),
            Offset(foot.dx - 2.6, y),
            Offset(foot.dx - 6.4, y),
          ], true),
          Paint()..color = light.on(KitchenLight.steelShine),
        )
        ..drawRRect(
          RRect.fromLTRBR(foot.dx - 12, y - 27, foot.dx + 12, y - 23.6, const Radius.circular(2)),
          Paint()..color = light.on(KitchenLight.steel),
        )
        ..drawRect(
          Rect.fromLTRB(foot.dx - 11, y - 24, foot.dx + 11, y - 23),
          Paint()..color = light.on(KitchenLight.steelDeep),
        );
    }
  }

  void _printer(Canvas canvas, Size size) {
    final left = (size.width - l.printer) / 2, right = left + l.printer;
    final box = RRect.fromLTRBAndCorners(
      left,
      size.height - 37,
      right,
      size.height,
      topLeft: const Radius.circular(11),
      topRight: const Radius.circular(11),
    );
    canvas
      ..drawRRect(
        box.shift(const Offset(0, -3)).inflate(1),
        Paint()..color = const Color(0x24101028),
      )
      ..drawRRect(box, Paint()..color = light.on(KitchenLight.iron))
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          left,
          size.height - 37,
          right,
          size.height - 29,
          topLeft: const Radius.circular(11),
          topRight: const Radius.circular(11),
        ),
        Paint()..color = light.on(KitchenLight.panLight),
      )
      // The slot, and a lamp that is on while the printer works.
      ..drawRRect(
        RRect.fromLTRBR(
          left + 10,
          size.height - 9,
          right - 10,
          size.height + 6,
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF120D1C),
      )
      ..drawCircle(
        Offset(right - 20, size.height - 19),
        3.4,
        Paint()..color = printing ? const Color(0xFFFFC23C) : const Color(0xFF63C98A),
      );
    if (printing) {
      canvas.drawCircle(
        Offset(right - 20, size.height - 19),
        7,
        Paint()..color = const Color(0x44FFC23C),
      );
    }
  }

  @override
  bool shouldRepaint(_CounterPainter old) =>
      old.l != l || old.light != light || old.printing != printing;
}
