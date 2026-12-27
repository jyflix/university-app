import 'dart:math' as math;

import '../../../../core/core.dart';

/// Where somebody stands: the shoes, how tall they look there, and whether
/// they are on the campus side of the bar.
@immutable
class Spot {
  const Spot(this.at, this.tall, {this.inside = false});
  final Offset at;
  final double tall;
  final bool inside;
}

/// Everything at Banyan Gate, measured from the size of the picture. [clear]
/// is where the headline ends.
@immutable
class GateLayout {
  const GateLayout(this.size, this.clear);
  final Size size;
  final double clear;

  double get w => size.width;

  /// The line on the ground that the bar closes.
  double get floor => size.height - (size.height < 400 ? 58 : 72);

  /// Height of the pillars.
  double get tall => (floor - clear - 16).clamp(72, 176);
  double get left => w * .25;
  double get right => w * .715;
  double get gap => right - left;

  /// The narrow way beside the pillar for people who only show a card.
  double get wicket => w * .165;

  double get person => tall * .72;
  Offset get pivot => Offset(right - 5, floor - person * .37);
  double get boom => gap - 26;

  Rect get booth => Rect.fromLTRB(right + 17, floor - tall * .83, w + 16, floor + 5);

  /// The red lamp, on the pillar beside the bar.
  Offset get beacon => Offset(right, floor - tall * .56);

  /// The light on people and on the bar. The lamp shines on them after dark, so
  /// the night is weaker there than in the rest of the picture.
  static SkyTone lamplit(SkyTone tone) =>
      SkyTone(tone.top, tone.middle, tone.low, tone.night * .42, glow: tone.glow);

  double x(double share) => left + gap * share;

  /// The place at the bar, on one side or the other.
  Spot bar({required bool inside}) => inside
      ? Spot(Offset(x(.56), floor - tall * .045), person * .95, inside: true)
      : Spot(Offset(x(.5), floor + 21), person * 1.04);

  /// The place of number [i] behind the one at the bar, the nearest first. Those
  /// inside stand so that the arch ends above their hair.
  Spot behind(int i, {required bool inside}) => inside
      ? switch (i) {
          0 => Spot(Offset(x(.22), floor - tall * .11), person * .8, inside: true),
          1 => Spot(Offset(x(.86), floor - tall * .16), person * .68, inside: true),
          _ => Spot(Offset(x(.4), floor - tall * .2), person * .6, inside: true),
        }
      : switch (i) {
          0 => Spot(Offset(x(-.06), floor + 26), person),
          1 => Spot(Offset(x(1.2), floor + 27), person),
          _ => Spot(Offset(x(.92), floor + 30), person * 1.02),
        };

  /// The way from the bar out to the road, or in towards the clock tower.
  List<Spot> through({required bool out}) => out
      ? [
          bar(inside: true),
          Spot(Offset(x(.5), floor + 14), person, inside: false),
          Spot(Offset(x(.2), floor + 28), person * 1.04),
          Spot(Offset(-w * .16, floor + 34), person * 1.08),
        ]
      : [
          bar(inside: false),
          Spot(Offset(x(.52), floor + 2), person * .97),
          Spot(Offset(x(.6), floor - 14), person * .84, inside: true),
          Spot(Offset(right + w * .12, floor - 34), person * .6, inside: true),
        ];

  /// The way of somebody who is turned away: back down the road they came from.
  List<Spot> get back => [bar(inside: false), Spot(Offset(-w * .16, floor + 34), person * 1.06)];

  /// The way of somebody with a campus card, through the wicket. Each [lane] lies
  /// a little beside the others, so that people do not walk in one line.
  List<Spot> passer({required bool into, required int lane}) {
    final near = floor + 27 + lane * 4.0;
    final far = floor - 33 - lane * 3.0;
    final way = [
      Spot(Offset(-w * .14, near), person * .98),
      Spot(Offset(wicket, floor + 9), person * .9),
      Spot(Offset(wicket + 4, floor - 9), person * .8, inside: true),
      Spot(Offset(left + 20, far + 5), person * .64, inside: true),
      Spot(Offset(right + w * .12, far), person * .56, inside: true),
    ];
    return into ? way : way.reversed.toList();
  }

  /// Where a note hangs on the trunk of the banyan.
  Offset get trunk => Offset(4, floor - tall * .74);

  /// Where people start who walk up to the gate, outside the picture or far up
  /// the drive.
  Spot from({required bool inside}) => inside
      ? Spot(Offset(right + w * .1, floor - 36), person * .58, inside: true)
      : Spot(Offset(-w * .14, floor + 34), person * 1.05);

  /// How deep the leaves hang, 1 at the most. It is less where the gate is small,
  /// so that the name on the arch can be read.
  double get leafy => (tall / 140).clamp(.55, 1);

  /// Lower edge of the leaves at [x], from 0 to 1 across.
  double leaves(double x) =>
      clear + (15 + 26 * math.pow((x - .52).abs() * 2, 2.2) + 5 * math.sin(x * 17)) * leafy;

  @override
  bool operator ==(Object other) =>
      other is GateLayout && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}
