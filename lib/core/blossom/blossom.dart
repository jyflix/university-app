import 'package:flutter/widgets.dart';

import '../motion/ambient.dart';
import '../motion/motion.dart';
import 'blossom_painter.dart';
import 'blossom_spec.dart';

/// A flower. It opens when it first appears, and grows into a new flower when
/// [spec] changes.
class Blossom extends StatefulWidget {
  const Blossom(
    this.spec, {
    super.key,
    required this.size,
    this.bloomIn = false,
    this.sway = false,
    this.open,
    this.duration = const Duration(milliseconds: 900),
  });

  final BlossomSpec spec;
  final double size;

  /// Opens from a bud when first shown.
  final bool bloomIn;

  /// Turns gently, as if in a breeze.
  final bool sway;

  /// Holds the flower this far open, from 0 to 1, to show progress. When null, it
  /// opens by itself.
  final double? open;
  final Duration duration;

  @override
  State<Blossom> createState() => _BlossomState();
}

class _BlossomState extends State<Blossom> with TickerProviderStateMixin {
  late final _open = AnimationController(vsync: this, duration: widget.duration);
  late final _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );
  late BlossomSpec _from = widget.spec;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    widget.bloomIn && !context.calm ? _open.forward() : _open.value = 1;
  }

  @override
  void didUpdateWidget(Blossom old) {
    super.didUpdateWidget(old);
    if (old.spec == widget.spec) return;
    _from = _morph.value == 1 ? old.spec : BlossomSpec.lerp(_from, old.spec, _morph.value);
    context.calm ? _morph.value = 1 : _morph.forward(from: 0);
  }

  @override
  void dispose() {
    _open.dispose();
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _GrowingPainter(
            () => _flower(time.value),
            repaint: Listenable.merge([_open, _morph, if (widget.sway) time]),
          ),
        ),
      ),
    );
  }

  BlossomPainter _flower(double time) => BlossomPainter(
    spec: _morph.value == 1 ? widget.spec : _from,
    next: _morph.value == 1 ? null : widget.spec,
    morph: Moves.inOut.transform(_morph.value),
    open: widget.open ?? Curves.easeOutCubic.transform(_open.value),
    spin: widget.sway ? _breeze(time) : 0,
    shade: widget.size >= 20,
  );

  static double _breeze(double t) {
    // Two slow waves of different length, so the movement hardly ever repeats.
    final a = (t / 5.3) % 1, b = (t / 3.1) % 1;
    double wave(double x) =>
        (x < .5
            ? Curves.easeInOutSine.transform(x * 2)
            : Curves.easeInOutSine.transform(2 - x * 2)) -
        .5;
    return wave(a) * .034 + wave(b) * .012;
  }
}

/// Asks [now] for the flower each time it paints, so that no widget has to be
/// built again while the flower grows.
class _GrowingPainter extends CustomPainter {
  _GrowingPainter(this.now, {super.repaint});
  final BlossomPainter Function() now;

  @override
  void paint(Canvas canvas, Size size) => now().paint(canvas, size);

  @override
  bool shouldRepaint(_GrowingPainter old) => true;
}

/// The busy indicator: a flower that opens again and again.
class BlossomLoader extends StatefulWidget {
  const BlossomLoader(this.spec, {super.key, this.size = 44, this.color});
  final BlossomSpec spec;
  final double size;

  /// Draws a plain silhouette in this colour, for use on a button.
  final Color? color;

  @override
  State<BlossomLoader> createState() => _BlossomLoaderState();
}

class _BlossomLoaderState extends State<BlossomLoader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final open = (_c.value < .7 ? _c.value / .7 : (1 - _c.value) / .3).clamp(.05, 1.0);
        final spin = Curves.easeInOutCubic.transform(_c.value) * .4;
        return CustomPaint(
          size: Size.square(widget.size),
          painter: widget.color == null
              ? BlossomPainter(spec: widget.spec, open: open, spin: spin)
              : _SilhouettePainter(
                  widget.spec,
                  Curves.easeOut.transform(open),
                  spin,
                  widget.color!,
                ),
        );
      },
    ),
  );
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter(this.spec, this.open, this.spin, this.color);
  final BlossomSpec spec;
  final double open;
  final double spin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas
      ..translate(r, r)
      ..drawPath(blossomOutline(spec, r * (.3 + .7 * open), spin: spin), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) =>
      old.open != open || old.spin != spin || old.color != color;
}
