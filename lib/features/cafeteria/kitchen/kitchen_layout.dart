import 'dart:math' as math;

import '../../../core/core.dart';

/// Where everything in the kitchen is, for a scene of one size whose headline
/// ends at [clear].
@immutable
class KitchenLayout {
  const KitchenLayout(this.size, this.clear);
  final Size size;
  final double clear;

  bool get _low => size.height < 420;

  /// How many burners the stove has, and how many places the counter, before a
  /// rush adds more.
  int get least => size.width > 460 ? 4 : 3;

  /// The lower edge of the hood. The headline is painted on the hood.
  double get hood => clear + (_low ? 16 : 21);

  /// The height of the rail that the tickets are clipped to.
  double get rail => hood + (_low ? 16 : 20);
  double get _span => size.height - rail;

  /// The back edge of the counter in front, and the top of the stove.
  double get counter => size.height - math.max(42, _span * .235);
  double get stove => counter - math.max(25, _span * .14);
  double get panHeight => (_span * .15).clamp(20, 40);

  /// The size of a whole ticket. Four fit side by side on a phone. They end well
  /// above the pans, so that the food and its steam can be seen.
  Size get ticket => Size(
    ((size.width - 52) / 4).clamp(77, 112),
    (stove - panHeight - rail - (_low ? 12 : 19)).clamp(56, 100),
  );

  /// The size of the small stub that a ticket becomes on the stove and the
  /// counter.
  Size get stub {
    final h = (counter - stove - 5).clamp(20.0, 32.0);
    return Size(h * 1.24, h);
  }

  double get pitch => ticket.width + 8;

  /// Middle of place [i] on the rail when [n] tickets hang there, before the
  /// rail is pushed along.
  double slot(int i, int n) => overhang(n) > 0
      ? 14 + ticket.width / 2 + i * pitch
      : size.width / 2 + (i - (n - 1) / 2) * pitch;

  /// How many pixels of the rail do not fit on the screen with [n] tickets.
  double overhang(int n) => math.max(0, n * pitch - 8 + 28 - size.width);

  double burner(int i, int n) => size.width / n * (i + .5);
  double panWidth(int n) => math.min(panHeight * 2.4, size.width / n * .8);

  /// The sign at one end of the rail that counts what hangs beyond it.
  Rect sign({required bool right}) => Rect.fromCenter(
    center: Offset(right ? size.width - 39 : 39, (hood + rail) / 2 - 1),
    width: 66,
    height: 22,
  );

  /// Where the bell stands, to the left of the spike. The spike is in the corner,
  /// where its needle does not cross any stub.
  Offset get bell => Offset(size.width - 74, counter + 17);
  Offset get spike => Offset(size.width - 26, counter + 19);

  /// The middle of place [i] on the counter when it has [n] of them.
  double place(int i, int n) => 8 + (size.width - 112) / n * (i + .5);

  /// Radius of a plate, and how far its middle lies below the counter's back
  /// edge.
  double plate(int n) =>
      math.min((size.height - counter) * .45, (size.width - 112) / n * .3).clamp(12, 30);
  double plateDrop(int n) => math.max(plate(n) - 3, (size.height - counter) * .3);

  @override
  bool operator ==(Object other) =>
      other is KitchenLayout && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}
