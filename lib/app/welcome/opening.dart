import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../core/core.dart';
import 'garden_parts.dart';
import 'garden_plan.dart';

/// When things happen in the opening, in milliseconds.
abstract final class Story {
  static const length = 3800.0;

  /// The petal falls, then swings round its stem.
  static const fall = 1250.0, swing = 1050.0;
  static const heart = 2080.0, name = 1650.0, garland = 2420.0, sentence = 2620.0, button = 3050.0;
}

/// How far [ms] is between [from] and [to].
double span(double ms, double from, double to, [Curve curve = Curves.linear]) => curve.transform(((ms - from) / (to - from)).clamp(0.0, 1.0));

/// One petal rocks its way down, catches on its stem and swings round, and
/// leaves a petal at every fifth of the turn. At the top it stops and turns
/// pale: every gulmohar has one petal unlike the other four.
class OpeningFlower extends CustomPainter {
  OpeningFlower(this.ms, this.spot, this.time) : super(repaint: time);
  final double ms;

  /// Middle and radius of the finished flower.
  final (Offset, double) spot;
  final ValueNotifier<double> time;

  static const _whole = Flowers.gulmohar;
  static final _red = _petal();
  static final _pale = _petal(crown: _whole.crown, crownWidth: _whole.crownWidth, speckle: _whole.speckle, edge: _whole.crownEdge, base: _whole.crownBase);
  static final _heart = BlossomSpec(
    petals: 0, crown: _whole.crown, core: _whole.core, stamens: _whole.stamens, stamen: _whole.stamen, //
    edge: _whole.edge, base: _whole.base, vein: _whole.vein, coreColor: _whole.coreColor, stamenColor: _whole.stamenColor,
  );

  static BlossomSpec _petal({double crown = 1, double crownWidth = 1, double speckle = 0, Color? edge, Color? base}) => BlossomSpec(
        petals: 1, width: _whole.width, belly: _whole.belly, claw: _whole.claw, ruffle: _whole.ruffle, core: 0, crown: crown, crownWidth: crownWidth, speckle: speckle, //
        edge: _whole.edge, base: _whole.base, crownEdge: edge, crownBase: base, vein: _whole.vein, coreColor: _whole.coreColor,
      );

  /// Where the petal points when it catches, in degrees from upright.
  static const _catch = 55.0;

  /// Falling sets the pace, and it slows down on the way up to the top.
  static const _round = Cubic(.36, .2, .3, 1.04);

  @override
  void paint(Canvas canvas, Size size) {
    final (at, r) = spot;
    // Petals are measured from the flower they end up in.
    final long = r / _whole.crown;
    if (ms < Story.fall) return _falling(canvas, size, at, long);

    final angle = lerpDouble(_catch, 360, span(ms, Story.fall, Story.fall + Story.swing, _round))!;
    final bloom = span(ms, Story.heart, Story.heart + 620);
    final breeze = (math.sin(time.value * .6) * .006 + math.sin(time.value * .37 + 1) * .004) * bloom;
    canvas
      ..translate(at.dx, at.dy)
      ..scale(1 + .045 * math.sin(math.pi * span(ms, Story.heart + 60, Story.heart + 460)));
    for (var k = 4; k > 0; k--) {
      final past = angle - 72 * k;
      // Each one is carried a little too far, and springs back.
      final place = past < 0 ? angle : 72 * k + 11 * math.sin(math.pi * (past / 62).clamp(0, 1)) * (1 - (past / 62).clamp(0, 1));
      paintBlossom(canvas, long, _red, spin: place / 360 + breeze);
    }
    final pale = span(angle, 306, 354);
    paintBlossom(canvas, long * lerpDouble(1, _whole.crown, pale)!, BlossomSpec.lerp(_red, _pale, pale), spin: angle / 360 + breeze);
    if (bloom > 0) paintBlossom(canvas, r, _heart, open: .35 + .65 * bloom, spin: breeze - (.35 + .65 * bloom - 1) * .18);
  }

  void _falling(Canvas canvas, Size size, Offset at, double long) {
    final f = ms / Story.fall;
    // One full rock of the cradle, which ends where the stem catches it.
    final rock = 2 * math.pi * (1 - f), side = math.cos(rock);
    final turn = (90 - (90 - _catch) * side) * math.pi / 180;
    // It falls away from the eye, into the picture.
    final near = lerpDouble(1.7, 1, Curves.easeOutSine.transform(f))!;
    // The weight of a petal lies past its middle, and that is what falls.
    final lead = Offset(math.sin(turn), -math.cos(turn)) * long * .6 * near;
    const caught = _catch * math.pi / 180;
    final sway = lerpDouble(size.width * .27, size.width * .16, f)!;
    final rest = at + Offset(math.sin(caught), -math.cos(caught)) * long * .6;
    final middle = Offset(
      lerpDouble(size.width * .47, rest.dx - sway, f)! + sway * side,
      lerpDouble(-long * .3, rest.dy, f)! + long * .2 * (1 - math.cos(rock * 2)) / 2,
    );
    final stem = middle - lead;
    canvas
      ..translate(stem.dx, stem.dy)
      ..rotate(turn)
      ..scale(near * (1 - .5 * math.pow(math.sin(rock), 2)), near);
    paintBlossom(canvas, long, _red);
  }

  @override
  bool shouldRepaint(OpeningFlower old) => old.ms != ms || old.spot != spot;
}

/// The other twelve flowers. They open one after another behind the first, and
/// later run off its edge into the strip, like beads on a string.
class Garland extends StatelessWidget {
  const Garland({super.key, required this.plan, required this.ms, required this.pulled, required this.page});
  final GardenPlan plan;
  final double ms;

  /// How far the string has been pulled out, 0 to 1.
  final double pulled;
  final double page;

  /// Size at which the flowers are painted, before they shrink.
  static const _drawn = 120.0;

  @override
  Widget build(BuildContext context) => Flow.unwrapped(
        clipBehavior: Clip.none,
        delegate: _String(this, Ambient.of(context)),
        children: [for (final role in Role.values) Blossom(RoleLook.of(role).flower, size: _drawn)],
      );
}

class _String extends FlowDelegate {
  _String(this.of, this.time) : super(repaint: time);
  final Garland of;
  final ValueNotifier<double> time;

  /// Where on the ring the string comes off, clockwise from the top.
  static const _exit = 1.36;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) => const BoxConstraints.tightFor(width: Garland._drawn, height: Garland._drawn);

  @override
  void paintChildren(FlowPaintingContext context) {
    for (var i = Role.values.length - 1; i > 0; i--) {
      final bead = _bead(i);
      if (bead != null) _paint(context, i, bead);
    }
    // The first flower is still the big one. It leaves a small one in the row.
    final grown = span(of.pulled, .38, .8, Moves.spring);
    final (at, size) = of.plan.slot(0, of.page);
    _paint(context, 0, (at, size * grown, (1 - grown) * -.2));
  }

  void _paint(FlowPaintingContext context, int i, (Offset, double, double) bead) {
    final (at, size, turn) = bead;
    if (size < 1 || at.dx + size < 0 || at.dx - size > context.size.width) return;
    final m = Matrix4.translationValues(at.dx, at.dy, 0)
      ..rotateZ(turn * 2 * math.pi)
      ..scaleByDouble(size / Garland._drawn, size / Garland._drawn, 1, 1)
      ..translateByDouble(-Garland._drawn / 2, -Garland._drawn / 2, 0, 1);
    context.paintChild(i, transform: m);
  }

  /// Middle, size and turn of flower [i]. The one nearest the way out is the
  /// first of the row.
  (Offset, double, double)? _bead(int i) {
    final (middle, r) = of.plan.opening;
    final ring = r * GardenPlan.ring, size = r * GardenPlan.bud * 2, pulled = of.pulled;
    final start = (75.0 - 30 * (i - 1)) % 360;
    final wait = Story.garland + (start ~/ 30) * 42;
    final open = span(of.ms, wait, wait + 560, Moves.spring);
    if (open <= 0) return null;
    final sway = math.sin(time.value * .5) * .02 * (1 - pulled);
    final angle = start * math.pi / 180 + sway - (1 - open) * .6;
    Offset onRing(double a, double far) => middle + Offset(math.sin(a), -math.cos(a)) * far;
    if (pulled == 0) return (onRing(angle, ring * lerpDouble(.5, 1, open)!), size * lerpDouble(.3, 1, open)!, (1 - open) * -.3);

    // They leave the ring at the right edge of the screen, past the words.
    final (end, small) = of.plan.slot(i, of.page);
    final out = onRing(_exit, ring);
    final curve = (end - out).distance * 1.2;
    final along = ring * ((_exit - angle) % (2 * math.pi));
    final total = along + curve;
    // All of them are pulled at one pace, and each slows down as it arrives.
    final pull = 5200 * math.pow(pulled, 1.7);
    var gone = pull / math.pow(1 + math.pow(pull / total, 4), .25);
    gone = lerpDouble(gone, total, span(pulled, .8, 1, Curves.easeInOut))!;
    if (gone < along) return (onRing(angle + gone / ring, ring), size, gone / size * .16);
    final u = ((gone - along) / curve).clamp(0.0, 1.0), v = 1 - u;
    final p1 = out + Offset(of.plan.framed ? 0 : math.cos(_exit) + .2, math.sin(_exit)) * (curve / 3), p2 = end + Offset(curve * (of.plan.framed ? .2 : .5), 0);
    final at = out * (v * v * v) + p1 * (3 * v * v * u) + p2 * (3 * v * u * u) + end * (u * u * u);
    return (at, lerpDouble(size, small, Curves.easeOut.transform(u))!, 0);
  }

  @override
  bool shouldRepaint(_String old) => old.of.ms != of.ms || old.of.pulled != of.pulled || old.of.page != of.page || old.of.plan.size != of.plan.size;
}

/// The name of the place and the one sentence about it.
class OpeningWords extends StatelessWidget {
  const OpeningWords({super.key, required this.plan, required this.ms, required this.gone, required this.ink});
  final GardenPlan plan;
  final double ms;

  /// 1 when the words have made room for the garden.
  final double gone;
  final Color ink;

  static const _who = 'Thirteen people keep this campus in bloom.', _you = 'You can be any of them.';
  static final _style = T.body.size(18).weight(460);

  /// Whether the first of the two sentences has room on one line.
  static bool _fits(BuildContext context, double room) {
    final p = TextPainter(text: TextSpan(text: _who, style: _style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))..layout();
    final fits = p.width <= room;
    p.dispose();
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final away = Curves.easeInCubic.transform(gone);
    final wide = span(ms, Story.name, Story.name + 1050, Moves.spring) * (1 - away);
    return Positioned(
      left: Gap.page,
      right: Gap.page,
      bottom: plan.sentenceBottom,
      child: Transform.translate(
        offset: Offset(-plan.size.width * away, 0),
        child: Opacity(
          opacity: 1 - away,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Opacity(
              opacity: span(ms, Story.name, Story.name + 380),
              child: SizedBox(
                width: plan.wide,
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  child: Text(University.short, style: T.style(80, lerpDouble(240, 790, wide)!.clamp(100, 800), width: lerpDouble(75, 116, wide)!.clamp(75, 125), height: .92, track: -2.2).tint(ink)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: span(ms, Story.name + 700, Story.name + 1000),
              child: Text('University, ${University.town}. Since ${University.founded}', style: T.lead.size(17).tint(ink)),
            ),
            SizedBox(height: plan.small ? 14 : 24),
            Opacity(
              opacity: span(ms, Story.sentence, Story.sentence + 400),
              child: LayoutBuilder(builder: (context, box) => EvenText('$_who${_fits(context, box.maxWidth) ? '\n' : ' '}$_you', style: _style.tint(ink.withValues(alpha: .86)))),
            ),
          ]),
        ),
      ),
    );
  }
}
