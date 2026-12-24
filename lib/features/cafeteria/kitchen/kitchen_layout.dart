import 'dart:math' as math;

import '../../../core/core.dart';

/// Where everything in the kitchen is, for a scene of one size whose headline
/// ends at [clear].
@immutable
class KitchenLayout {
  const KitchenLayout(this.size, this.clear);
  final Size size;
  final double clear;

  /// The lower edge of the hood. The headline is painted on the hood.
  double get hood => clear + (size.height < 420 ? 17 : 21);

  /// Where the clips hold on.
  double get rail => hood + (size.height < 420 ? 16 : 20);
  double get _span => size.height - rail;

  /// The back edge of the counter in front, and the top of the stove.
  double get counter => size.height - math.max(42, _span * .235);
  double get stove => counter - math.max(25, _span * .14);
  double get panHeight => (_span * .15).clamp(20, 40);

  Size get ticket {
    final h = (stove - panHeight - rail - 6).clamp(52.0, 100.0);
    return Size((h * .84).clamp(72, 82), h);
  }

  Size get stub {
    final h = (counter - stove - 5).clamp(20.0, 32.0);
    return Size(h * 1.24, h);
  }

  double get pitch => ticket.width + 8;

  /// Middle of place [i] on the rail when [n] tickets hang there, before the
  /// rail is pushed along.
  double slot(int i, int n) => overhang(n) > 0 ? 14 + ticket.width / 2 + i * pitch : size.width / 2 + (i - (n - 1) / 2) * pitch;

  /// How much of the rail lies beyond the right edge.
  double overhang(int n) => math.max(0, n * pitch - 8 + 28 - size.width);

  double burner(int i, int n) => size.width / n * (i + .5);
  double panWidth(int n) => math.min(panHeight * 2.4, size.width / n * .8);

  Offset get bell => Offset(size.width - 36, counter + 17);
  Offset get spike => Offset(size.width - 78, counter + 19);

  double place(int i, int n) => 8 + (size.width - 112) / n * (i + .5);

  /// Radius of a plate, and how far its middle lies below the counter's back
  /// edge.
  double plate(int n) => math.min((size.height - counter) * .45, (size.width - 112) / n * .3).clamp(12, 30);
  double plateDrop(int n) => math.max(plate(n) - 3, (size.height - counter) * .3);

  @override
  bool operator ==(Object other) => other is KitchenLayout && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}
