import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../core/core.dart';
import 'garden_plan.dart';

/// The name of a role, who plays it, and what they do.
class RolePage extends StatelessWidget {
  const RolePage({super.key, required this.role, required this.person, required this.off, required this.ink, required this.plan, required this.pinned, required this.onFlower});
  final Role role;
  final Person person;

  /// How far this page is from the middle, in pages.
  final double off;
  final Color ink;
  final GardenPlan plan;

  /// 1 when the label hangs by the flower.
  final double pinned;
  final VoidCallback onFlower;

  @override
  Widget build(BuildContext context) {
    final near = (1 - off.abs()).clamp(0.0, 1.0);
    final look = RoleLook.of(role);
    final (at, r) = plan.flower;
    return Stack(children: [
      Positioned(
        left: at.dx - r,
        top: at.dy - r,
        width: r * 2,
        height: r * 2,
        // The button below says it for screen readers.
        child: GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: onFlower),
      ),
      Positioned(
        right: math.max(12, plan.size.width - at.dx - r * 1.02),
        // Hangs near the lower petals, clear of the name below.
        bottom: plan.size.height - math.min(at.dy + r * .84, plan.wordsTop - 12),
        child: IgnorePointer(
          child: Opacity(
            opacity: (pinned * 2.5).clamp(0, 1),
            child: Transform.rotate(
              alignment: Alignment.topLeft,
              angle: .07 - off * .9 + (1 - pinned) * .5,
              child: Transform.scale(alignment: Alignment.topLeft, scale: 1 + .12 * (1 - pinned), child: _Label(look)),
            ),
          ),
        ),
      ),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        bottom: plan.wordsBottom,
        height: plan.words,
        child: IgnorePointer(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: FittedBox(
                  alignment: Alignment.bottomLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(role.label, maxLines: 1, style: T.style(58, lerpDouble(260, 780, near)!, width: lerpDouble(75, 114, near)!, height: 1, track: -1.6).tint(ink)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FaceAvatar.of(person, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(person.styled, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.size(18).tint(ink)),
                  const SizedBox(height: 1),
                  // Always two lines tall, so every name sits at the same height.
                  SizedBox(height: 44 * plan.scale, child: EvenText(role.line, style: T.body.size(16).weight(480).tint(ink.withValues(alpha: .86)))),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }
}

/// A herbarium label pinned beside the flower.
class _Label extends StatelessWidget {
  const _Label(this.look);
  final RoleLook look;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 176),
        child: Slip(
          paper: Paper.white,
          lift: .7,
          padding: const EdgeInsets.fromLTRB(11, 7, 12, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(look.flowerName, style: T.label.weight(700)),
            EvenText(look.why, style: T.tiny.tint(Hues.slipInkSoft)),
          ]),
        ),
      );
}

/// Text that breaks into lines of about the same length, so no word is left
/// alone on the last one.
class EvenText extends StatefulWidget {
  const EvenText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  State<EvenText> createState() => _EvenTextState();
}

class _EvenTextState extends State<EvenText> {
  (String, double, TextScaler)? _for;
  double _width = 0;

  /// The narrowest width that needs no more lines than [room] does.
  double _fit(double room, TextScaler scaler) {
    final now = (widget.text, room, scaler);
    if (_for == now) return _width;
    _for = now;
    final p = TextPainter(text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(widget.style)), textDirection: TextDirection.ltr, textScaler: scaler)..layout(maxWidth: room);
    final tall = p.height;
    var tight = 0.0, loose = room;
    while (loose - tight > 2) {
      final width = (tight + loose) / 2;
      p.layout(maxWidth: width);
      p.height > tall ? tight = width : loose = width;
    }
    p.dispose();
    return _width = loose;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Align(
          alignment: Alignment.topLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox(width: _fit(box.maxWidth, MediaQuery.textScalerOf(context)), child: Text(widget.text, style: widget.style)),
        ),
      );
}

/// All thirteen flowers in a row. The middle one is the one you are on.
class FlowerStrip extends StatelessWidget {
  const FlowerStrip({super.key, required this.plan, required this.page, required this.onPick});
  final GardenPlan plan;
  final double page;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        for (final (i, role) in Role.values.indexed) ?_flower(i, role),
      ]);

  Widget? _flower(int i, Role role) {
    final (at, size) = plan.slot(i, page);
    if (at.dx < -GardenPlan.step || at.dx > plan.size.width + GardenPlan.step) return null;
    return Positioned(
      left: at.dx - GardenPlan.step / 2,
      top: 0,
      bottom: 0,
      width: GardenPlan.step,
      child: Press(
        onTap: () => onPick(i),
        give: .82,
        label: role.label,
        selected: (i - page).abs() < .5,
        child: Center(
          child: OverflowBox(
            maxWidth: 60,
            maxHeight: 60,
            child: Transform.rotate(angle: (i - page) * .8, child: Blossom(RoleLook.of(role).flower, size: size)),
          ),
        ),
      ),
    );
  }
}

/// The one button of the opening and the garden. It stays where it is and only
/// changes what it says.
class GardenButton extends StatelessWidget {
  const GardenButton({super.key, required this.label, required this.fill, required this.ink, required this.onTap});
  final String label;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press.builder(
        onTap: onTap,
        label: label,
        builder: (context, pressed) => ExcludeSemantics(
          child: DecoratedBox(
            decoration: ShapeDecoration(color: fill, shape: Corners.soft(24)),
            child: SizedBox(
              height: 58,
              width: double.infinity,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _glide(context, Swap(up: 10, alignment: Alignment.center, child: Text(label, key: ValueKey(label), style: T.style(19, 680 + 80 * pressed, width: 104 + 16 * pressed, height: 1.1).tint(ink)))),
                const SizedBox(width: 10),
                Transform.translate(offset: Offset(6 * pressed, 0), child: Icon(Icons.arrow_forward_rounded, color: ink, size: 22)),
              ]),
            ),
          ),
        ),
      );

  /// The arrow glides to its new place when the name is longer. Unlike `Resize`
  /// this never cuts off the words, which come from below.
  Widget _glide(BuildContext context, Widget words) => context.calm ? words : AnimatedSize(duration: Moves.brisk, curve: Moves.ease, clipBehavior: Clip.none, child: words);
}

/// Folds up as one role's flower and opens as the next one's.
class TurningFlower extends CustomPainter {
  TurningFlower(this.page, this.time, {this.open = 1, this.still = 0}) : super(repaint: time);
  final double page;
  final ValueNotifier<double> time;

  /// 0 is a closed bud, 1 a full bloom.
  final double open;

  /// 1 when no breeze reaches it.
  final double still;

  /// Turns at which each flower rests: about a quarter further than the one
  /// before, and always upright, which is how the curtain picks it up.
  static final _rest = () {
    final turns = [0.0];
    for (final role in Role.values.skip(1)) {
      final f = RoleLook.of(role).flower;
      final alike = f.crown == 1 && f.crownEdge == f.edge ? 1 / f.petals : 1.0;
      turns.add(((turns.last + .25) / alike).round() * alike);
    }
    return turns;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (open <= 0) return;
    final i = page.floor().clamp(0, Role.values.length - 1), j = math.min(i + 1, Role.values.length - 1);
    final f = (page - i).clamp(0.0, 1.0);
    final fold = math.pow(math.sin(math.pi * f), 1.3).toDouble();
    final morph = Curves.easeInOut.transform(((f - .28) / .44).clamp(0, 1));
    final breeze = (math.sin(time.value * .6) * .006 + math.sin(time.value * .37 + 1) * .004) * (1 - still);
    canvas.translate(size.width / 2, size.height / 2);
    paintBlossom(
      canvas,
      size.width / 2 * (1 - .46 * fold),
      RoleLook.of(Role.values[i]).flower,
      next: morph == 0 ? null : RoleLook.of(Role.values[j]).flower,
      morph: morph,
      open: open * (1 - .62 * fold),
      spin: lerpDouble(_rest[i], _rest[j], f)! + breeze,
    );
  }

  @override
  bool shouldRepaint(TurningFlower old) => old.page != page || old.open != open || old.still != still;
}
