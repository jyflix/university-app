import 'dart:math' as math;

import '../../../../core/core.dart';

/// Attendance in one course as a branch. Every class you came to is a leaf on
/// it, every one you missed lies on the ground.
class LeafBranch extends StatefulWidget {
  const LeafBranch({super.key, required this.tally, required this.tone});
  final Tally tally;
  final Color tone;

  @override
  State<LeafBranch> createState() => _LeafBranchState();
}

class _LeafBranchState extends State<LeafBranch> with SingleTickerProviderStateMixin, InView {
  late final _grown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void arrived() => context.calm ? _grown.value = 1 : _grown.forward();

  @override
  void dispose() {
    _grown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${widget.tally.present} of ${widget.tally.held} classes attended',
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, 148),
        painter: _BranchPainter(
          widget.tally.held,
          widget.tally.present,
          widget.tone,
          _grown,
          Ambient.of(context),
          dark: context.hues.dark,
        ),
      ),
    ),
  );
}

class _BranchPainter extends CustomPainter {
  _BranchPainter(this.held, this.present, this.tone, this.growth, this.time, {required this.dark})
    : super(repaint: Listenable.merge([growth, time]));
  final int held;
  final int present;
  final Color tone;
  final Animation<double> growth;
  final ValueNotifier<double> time;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final grown = growth.value;
    final w = size.width;
    final floor = size.height - 12;
    final bark = dark ? const Color(0xFF8A6A5C) : const Color(0xFF6B4A3E);
    Offset on(double t) {
      // The point [t] of the way along the branch: one quadratic curve that
      // enters from the left edge.
      const a = Offset(-.06, .62), b = Offset(.45, .52), c = Offset(.97, .22);
      final u = 1 - t;
      final p = a * (u * u) + b * (2 * u * t) + c * (t * t);
      return Offset(p.dx * w, p.dy * size.height + math.sin(time.value * .6 + t * 2) * 1.6 * t);
    }

    final reach = Curves.easeOutCubic.transform((grown / .55).clamp(0, 1));
    final limb = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = bark;
    const n = 22;
    for (var i = 0; i < n * reach; i++) {
      canvas.drawLine(
        on(i / n),
        on(math.min(1, (i + 1) / n)),
        limb..strokeWidth = 7.5 - 5.5 * i / n,
      );
    }

    final light = Color.lerp(tone, Colors.white, .28)!,
        deep = Color.lerp(tone, const Color(0xFF1C1030), .2)!;
    final leaf = (w * 2.3 / math.max(8, present)).clamp(20.0, 34.0);
    for (var i = 0; i < present; i++) {
      final k = (i + .8) / present;
      final open = Moves.bouncy.transform(((grown * 1.9 - .25 - k * .6) / .35).clamp(0, 1));
      if (open <= 0) continue;
      final side = i.isEven ? -1.0 : 1.0;
      final sway = math.sin(time.value * 1.1 + i * 1.3) * .06;
      _leaf(
        canvas,
        on(k),
        leaf * open * (.86 + .28 * ((i * 7) % 5) / 5),
        1.38 + side * (.98 - k * .3) + sway,
        i % 3 == 0 ? light : tone,
        deep,
      );
    }

    // The ground, and what fell on it.
    canvas.drawLine(
      Offset(0, floor + 5),
      Offset(w, floor + 5),
      Paint()
        ..strokeWidth = 1
        ..color = bark.withValues(alpha: .35),
    );
    final d = Dice(held * 7 + present);
    final dry = dark ? const Color(0xFF9A8061) : const Color(0xFFB58F5E);
    for (var i = 0; i < held - present; i++) {
      final fall = Curves.easeIn.transform(
        ((grown - .5 - .2 * i / (held - present)) / .3).clamp(0, 1),
      );
      if (fall <= 0) continue;
      final x = w * (.1 + .84 * ((i + .2 + d.unit() * .6) / math.max(1, held - present)));
      final y = floor - (1 - fall) * size.height * .55;
      _leaf(
        canvas,
        Offset(x + math.sin(fall * 7 + i) * 9 * (1 - fall), y),
        leaf * .92,
        (i.isEven ? 1 : -1) * (1.5 + (d.unit() - .5) * .3) + (1 - fall) * 3,
        dry,
        Color.lerp(dry, const Color(0xFF3A2410), .35)!,
      );
    }
  }

  void _leaf(Canvas canvas, Offset at, double len, double angle, Color color, Color rib) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    final w = len * .3;
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-w * 1.3, -len * .3, -w, -len * .8, 0, -len)
          ..cubicTo(w, -len * .8, w * 1.3, -len * .3, 0, 0),
        Paint()..color = color,
      )
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(w * 1.3, -len * .3, w, -len * .8, 0, -len)
          ..close(),
        Paint()..color = rib.withValues(alpha: .3),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.present != present || old.held != held || old.tone != tone || old.dark != dark;
}
