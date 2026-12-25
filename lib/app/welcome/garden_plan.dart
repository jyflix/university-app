import 'dart:math' as math;

import '../../core/core.dart';

/// Where everything in the garden goes on a given screen. Built from the
/// bottom up, and the flower gets whatever room is left.
class GardenPlan {
  GardenPlan(this.size, this.pad, double scale) : scale = math.min(scale, 1.2);

  GardenPlan.of(BuildContext context) : this(MediaQuery.sizeOf(context), MediaQuery.paddingOf(context), MediaQuery.textScalerOf(context).scale(16) / 16);

  final Size size;
  final EdgeInsets pad;
  final double scale;

  bool get small => size.height < 700;

  /// On a tablet the garden stands in the middle of the screen, on a field of
  /// its own colour. A flower cut off at its edge would hang in the air there.
  bool get framed => size.width > 480;
  double get wide => size.width - Gap.page * 2;

  double get button => 58;
  double get buttonBottom => math.max(14, pad.bottom) + (small ? 0 : 8);
  double get stripBottom => buttonBottom + button + (small ? 4 : 12);
  double get strip => small ? 58 : 66;
  double get wordsBottom => stripBottom + strip + (small ? 4 : 12);
  double get words => (small ? 126 : 138) * scale;
  double get top => pad.top + 10 + 50 * scale;

  /// The top of the role's name, which nothing above may cross.
  double get wordsTop => size.height - wordsBottom - words;

  (Offset, double) get flower {
    final room = wordsTop - top;
    return (Offset(size.width * .5, top + room * .5), math.min(size.width * .47, room * .5));
  }

  // The opening ------------------------------------------------------------

  double get sentenceBottom => buttonBottom + button + (small ? 16 : 28);
  double get nameBottom => sentenceBottom + 50 * scale + (small ? 14 : 24);

  /// How far the ring of small flowers lies from the middle of the big one,
  /// and how large they are, both as a share of its radius.
  static const ring = 1.1, bud = .36;

  /// The first flower, with room around it for the other twelve.
  (Offset, double) get opening {
    final bottom = size.height - nameBottom - 27 * scale - wide * .19;
    final room = bottom - pad.top;
    return (Offset(size.width * .5, pad.top + room * .5), math.min(size.width * (framed ? .5 / (ring + bud) : .4), room * .5 / (ring + bud)));
  }

  // The strip --------------------------------------------------------------

  static const step = 48.0;

  /// The middle of flower [i] in the strip and its size, while the garden shows
  /// [page].
  (Offset, double) slot(int i, double page) {
    final off = i - page;
    return (
      Offset(size.width / 2 + off * step + off.clamp(-1.0, 1.0) * 9, size.height - stripBottom - strip / 2),
      28 + 22 * Curves.easeOut.transform((1 - off.abs()).clamp(0.0, 1.0)),
    );
  }
}
