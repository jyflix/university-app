import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice, stableHash;
import '../motion/motion.dart';

/// A handwritten signature made up from [name], the same one every time. It
/// writes itself when [signed] turns true.
class Signature extends StatefulWidget {
  const Signature(
    this.name, {
    super.key,
    this.signed = true,
    this.color = const Color(0xFF1B2E8A),
    this.size = const Size(132, 44),
    this.onDone,
  });
  final String name;
  final bool signed;
  final Color color;
  final Size size;
  final VoidCallback? onDone;

  @override
  State<Signature> createState() => _SignatureState();
}

class _SignatureState extends State<Signature> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: widget.signed ? 1 : 0,
  );

  @override
  void didUpdateWidget(Signature old) {
    super.didUpdateWidget(old);
    if (widget.signed == old.signed) return;
    if (!widget.signed) {
      _c.value = 0;
    } else if (context.calm) {
      _c.value = 1;
      afterFrame(this, widget.onDone);
    } else {
      _c.forward(from: 0).whenComplete(() => widget.onDone?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.signed ? 'Signed by ${widget.name}' : 'Not signed yet',
    child: CustomPaint(
      size: widget.size,
      painter: _SignaturePainter(widget.name, _c, widget.color),
    ),
  );
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.name, this.t, this.color) : super(repaint: t);
  final String name;
  final Animation<double> t;
  final Color color;

  static Path write(String name, Size size) {
    final words = name.split(' ');
    final d = Dice(stableHash(name));
    final h = size.height;
    final base = h * .68;
    final p = Path();
    final n = name.length.clamp(6, 14);
    final step = size.width * .86 / (n + 2);
    var x = step * .4;
    // Everyone starts their name in their own way.
    switch (d.next(4)) {
      case 0:
        p
          ..moveTo(x, base - h * .28)
          ..cubicTo(
            x + step * .2,
            base - h * .72,
            x + step * 1.5,
            base - h * .78,
            x + step * 1.1,
            base - h * .1,
          )
          ..cubicTo(
            x + step * .8,
            base + h * .3,
            x - step * .6,
            base + h * .16,
            x + step * .5,
            base - h * .12,
          );
      case 1:
        p
          ..moveTo(x + step * 1.3, base - h * .5)
          ..cubicTo(
            x + step * .7,
            base - h * .74,
            x - step * .5,
            base - h * .56,
            x + step * .3,
            base - h * .3,
          )
          ..cubicTo(
            x + step * 1.7,
            base - h * .12,
            x + step * .9,
            base + h * .16,
            x - step * .2,
            base - h * .04,
          );
      case 2:
        p
          ..moveTo(x + step * .2, base)
          ..cubicTo(
            x + step * .4,
            base - h * .5,
            x + step * .6,
            base - h * .84,
            x + step * .9,
            base - h * .58,
          )
          ..cubicTo(
            x + step * 1.1,
            base - h * .3,
            x + step * 1.0,
            base - h * .1,
            x + step * 1.2,
            base,
          )
          ..cubicTo(
            x + step * .9,
            base - h * .3,
            x - step * .1,
            base - h * .34,
            x + step * .5,
            base - h * .2,
          );
      default:
        p
          ..moveTo(x + step * .5, base - h * .6)
          ..cubicTo(x + step * .3, base - h * .2, x + step * .4, base + h * .1, x + step * .2, base)
          ..cubicTo(
            x - step * .4,
            base - h * .3,
            x + step * .3,
            base - h * .86,
            x + step * 1.3,
            base - h * .56,
          )
          ..cubicTo(
            x + step * 1.6,
            base - h * .3,
            x + step * .9,
            base - h * .22,
            x + step * .5,
            base - h * .26,
          );
    }
    x += step * 1.7;
    p.quadraticBezierTo(x - step * .5, base - h * .3, x, base);
    // Then a run of loops that grows calmer.
    for (var i = 0; i < n - 2; i++) {
      final tall = d.chance(.24) || (words.length > 1 && i == words.first.length - 1);
      final deep = d.chance(.16);
      final up = h * (tall ? .56 : .13 + d.unit() * .16);
      final down = h * (deep ? .26 : .02);
      final lean = step * (.35 + d.unit() * .3);
      p
        ..cubicTo(
          x + lean * .4,
          base - up * .4,
          x + lean + step * .3,
          base - up * 1.1,
          x + lean * .8,
          base - up,
        )
        ..cubicTo(
          x + lean * .3,
          base - up * .5,
          x + step * .35,
          base + down,
          x + step,
          base - h * .02,
        );
      x += step;
    }
    if (d.chance(.6)) {
      // A flourish back under the name.
      p
        ..cubicTo(
          x + step * .8,
          base - h * .2,
          x + step * 1.6,
          base - h * .02,
          x + step * .4,
          base + h * .16,
        )
        ..quadraticBezierTo(size.width * .42, base + h * .3, size.width * .16, base + h * .2);
    } else {
      p.cubicTo(
        x + step * .6,
        base - h * .34,
        x + step * 1.2,
        base - h * .1,
        x + step * 1.9,
        base - h * .22,
      );
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value <= 0) return;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = size.height * .045
      ..color = color;
    final path = write(name, size);
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * Curves.easeInOutSine.transform(t.value)), ink);
    }
  }

  @override
  bool shouldRepaint(_SignaturePainter old) => old.name != name || old.color != color;
}
