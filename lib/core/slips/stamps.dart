import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice, stableHash;
import '../design/hues.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import 'fresh.dart';

/// A rubber stamp impression in office ink.
///
/// [RubberStamp.new] is a box with one or two lines. [RubberStamp.round] is the
/// circular office seal with text running around the rim.
class RubberStamp extends StatelessWidget {
  const RubberStamp(
    this.text, {
    super.key,
    this.sub,
    this.color = Hues.stampInk,
    this.size = 24,
    this.angle = -.12,
  }) : rim = null;

  const RubberStamp.round(
    this.text, {
    super.key,
    required String this.rim,
    this.sub,
    this.color = Hues.stampInk,
    this.size = 108,
    this.angle = -.2,
  });

  final String text;
  final String? sub;

  /// Text around the edge of a round seal.
  final String? rim;
  final Color color;

  /// Height of the letters, or the diameter of a round seal.
  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final painter = rim == null
        ? _BoxStampPainter(text, sub, color, size)
        : _RoundStampPainter(text, rim!, sub, color);
    final area = rim == null ? _BoxStampPainter.measure(text, sub, size) : Size.square(size);
    return Semantics(
      label: 'Stamped: $text${sub == null ? '' : ', $sub'}',
      child: Transform.rotate(
        angle: angle,
        child: RepaintBoundary(
          child: CustomPaint(size: area, painter: painter),
        ),
      ),
    );
  }
}

TextPainter _line(
  String s,
  double size,
  Color color, {
  double weight = 780,
  double width = 82,
  double track = .6,
}) => TextPainter(
  text: TextSpan(
    text: s,
    style: T.style(size, weight, width: width, height: 1, track: track, tabular: true).tint(color),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// Runs [draw] and then wears the ink away in places, the way a real stamp
/// prints. The same [seed] always gives the same worn places.
void _inked(Canvas canvas, Size size, int seed, void Function() draw) {
  final area = (Offset.zero & size).inflate(6);
  canvas.saveLayer(area, Paint());
  draw();
  final d = Dice(seed);
  final gap = Paint()..blendMode = BlendMode.dstOut;
  final n = (size.width * size.height / 42).clamp(30, 420).round();
  for (var i = 0; i < n; i++) {
    gap.color = const Color(0xFF000000).withValues(alpha: .25 + d.unit() * .6);
    canvas.drawCircle(
      Offset(d.unit() * size.width, d.unit() * size.height),
      .35 + d.unit() * d.unit() * 1.9,
      gap,
    );
  }
  // One side always presses lighter.
  final a = d.unit() * 2 * math.pi;
  final c = size.center(Offset.zero);
  final r = size.longestSide * .62;
  gap
    ..shader = ui.Gradient.linear(
      c + Offset(math.cos(a), math.sin(a)) * r,
      c - Offset(math.cos(a), math.sin(a)) * r,
      [const Color(0x66000000), const Color(0x00000000)],
      const [0, .55],
    )
    ..color = const Color(0xFF000000);
  canvas
    ..drawRect(area, gap)
    ..restore();
}

class _BoxStampPainter extends CustomPainter {
  _BoxStampPainter(this.text, this.sub, this.color, this.size);
  final String text;
  final String? sub;
  final Color color;
  final double size;

  static Size measure(String text, String? sub, double size) {
    final a = _line(text, size, Hues.stampInk);
    final b = sub == null ? null : _line(sub, size * .48, Hues.stampInk, weight: 680);
    return Size(
      math.max(a.width, b?.width ?? 0) + size * 1.1,
      a.height + (b == null ? 0 : b.height + size * .1) + size * .72,
    );
  }

  @override
  void paint(Canvas canvas, Size area) => _inked(canvas, area, stableHash(text), () {
    final ink = color.withValues(alpha: .9);
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..color = ink
      ..strokeWidth = size * .105;
    final box = (Offset.zero & area).deflate(size * .06);
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(size * .24)), frame);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(size * .15), Radius.circular(size * .14)),
      frame..strokeWidth = size * .035,
    );
    final a = _line(text, size, ink);
    final b = sub == null ? null : _line(sub!, size * .48, ink, weight: 680);
    final h = a.height + (b == null ? 0 : b.height + size * .1);
    a.paint(canvas, Offset((area.width - a.width) / 2, (area.height - h) / 2 + size * .04));
    b?.paint(
      canvas,
      Offset((area.width - b.width) / 2, (area.height - h) / 2 + a.height + size * .12),
    );
  });

  @override
  bool shouldRepaint(_BoxStampPainter old) =>
      old.text != text || old.sub != sub || old.color != color || old.size != size;
}

class _RoundStampPainter extends CustomPainter {
  _RoundStampPainter(this.text, this.rim, this.sub, this.color);
  final String text;
  final String rim;
  final String? sub;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _inked(canvas, size, stableHash(text + rim), () {
    final ink = color.withValues(alpha: .9);
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = ink;
    canvas
      ..drawCircle(c, r * .965, ring..strokeWidth = r * .055)
      ..drawCircle(c, r * .88, ring..strokeWidth = r * .02)
      ..drawCircle(c, r * .6, ring..strokeWidth = r * .028);

    // Rim text, spread evenly with a star where it starts.
    final letters = '* $rim '.split('');
    final glyphs = [
      for (final ch in letters) _line(ch, r * .215, ink, weight: 740, width: 90, track: 0),
    ];
    final total = glyphs.fold(0.0, (s, g) => s + g.width);
    final track = r * .74;
    final extra = math.max(0.0, (2 * math.pi * track - total) / letters.length);
    var angle = -math.pi / 2;
    for (final (i, g) in glyphs.indexed) {
      final w = g.width + extra;
      final mid = angle + w / 2 / track;
      canvas
        ..save()
        ..translate(c.dx + math.cos(mid) * track, c.dy + math.sin(mid) * track)
        ..rotate(mid + math.pi / 2);
      if (letters[i] == '*') {
        canvas.drawPath(_star(r * .075), Paint()..color = ink);
      } else {
        g.paint(canvas, Offset(-g.width / 2, -g.height / 2));
      }
      canvas.restore();
      angle += w / track;
    }

    var main = _line(text, r * .3, ink);
    final room = r * 1.06;
    if (main.width > room) main = _line(text, r * .3 * room / main.width, ink);
    final low = sub == null ? null : _line(sub!, r * .185, ink, weight: 660);
    final h = main.height + (low == null ? 0 : low.height + r * .05);
    main.paint(canvas, Offset(c.dx - main.width / 2, c.dy - h / 2));
    low?.paint(canvas, Offset(c.dx - low.width / 2, c.dy - h / 2 + main.height + r * .05));
  });

  static Path _star(double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 - math.pi / 2;
      final d = i.isEven ? r : r * .45;
      i == 0
          ? p.moveTo(math.cos(a) * d, math.sin(a) * d)
          : p.lineTo(math.cos(a) * d, math.sin(a) * d);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(_RoundStampPainter old) =>
      old.text != text || old.sub != sub || old.rim != rim || old.color != color;
}

/// Brings a stamp down on its child. When [down] turns true the stamp drops,
/// hits, and the paper jumps. If [down] is true from the start it is just there.
class Stamped extends StatefulWidget {
  const Stamped({
    super.key,
    required this.down,
    this.says,
    this.newest = true,
    required this.stamp,
    required this.child,
    this.at = const Alignment(.8, .6),
    this.corner,
    this.spot,
  });
  final bool down;

  /// What the stamp says, for a paper that is stamped more than once. When this
  /// changes, the next stamp falls.
  final Object? says;

  /// Whether this is the latest mark on the paper. That one is made again on a
  /// [Fresh] page.
  final bool newest;
  final Widget stamp;
  final Widget child;

  /// Where the stamp lands on the child, unless [corner] or [spot] is given.
  final Alignment at;

  /// Exact distance of the stamp from the right and bottom edges. Use it with
  /// a [StampSpot] in the form, so ink never covers writing.
  final Offset? corner;

  /// Where the middle of the stamp lands, as a share of the child's width and
  /// height. Ink beyond the edge of the child is cut off.
  final Offset? spot;

  @override
  State<Stamped> createState() => _StampedState();
}

class _StampedState extends State<Stamped> with SingleTickerProviderStateMixin, FreshMark {
  @override
  AnimationController get mark => _c;
  @override
  bool get newest => widget.down && widget.newest;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: widget.down ? 1 : 0,
  )..addListener(_watch);
  bool _hit = false;
  static const _impact = .34;

  void _watch() {
    if (!_hit && _c.value >= _impact) {
      _hit = true;
      Buzz.thud(context);
    }
  }

  @override
  void didUpdateWidget(Stamped old) {
    super.didUpdateWidget(old);
    if (widget.down == old.down && (widget.says == old.says || !widget.down)) return;
    if (!widget.down) {
      _c.value = 0;
      return;
    }
    _hit = false;
    if (context.calm) {
      _hit = true;
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _falling(double t, double drop, double after) => Opacity(
    opacity: t < _impact ? drop * .85 : 1,
    child: Transform.scale(
      scale: ui.lerpDouble(2.7, .96, drop)! + .04 * Curves.easeOut.transform(after),
      child: widget.stamp,
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) {
      final t = _c.value;
      final drop = Curves.easeInQuart.transform((t / _impact).clamp(0, 1));
      final after = ((t - _impact) / (1 - _impact)).clamp(0.0, 1.0);
      final jolt = t <= _impact || t >= 1 ? 0.0 : math.exp(-after * 5.5) * math.cos(after * 26);
      return Transform.translate(
        offset: Offset(jolt * 1.6, jolt * 4.5),
        child: Transform.rotate(
          angle: jolt * .012,
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              child!,
              if (t > 0)
                if (widget.spot case final spot?)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRect(
                        clipBehavior: t < _impact ? Clip.none : Clip.hardEdge,
                        child: CustomSingleChildLayout(
                          delegate: _SpotLayout(spot),
                          child: _falling(t, drop, after),
                        ),
                      ),
                    ),
                  )
                else if (widget.corner case final corner?)
                  Positioned(
                    right: corner.dx,
                    bottom: corner.dy,
                    child: IgnorePointer(child: _falling(t, drop, after)),
                  )
                else
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(alignment: widget.at, child: _falling(t, drop, after)),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}

class _SpotLayout extends SingleChildLayoutDelegate {
  const _SpotLayout(this.spot);
  final Offset spot;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size child) =>
      Offset(size.width * spot.dx, size.height * spot.dy) - child.center(Offset.zero);

  @override
  bool shouldRelayout(_SpotLayout old) => old.spot != spot;
}

/// The blank circle on a form where a seal will go.
class StampSpot extends StatelessWidget {
  const StampSpot(this.label, {super.key, this.size = 100, this.used = false});
  final String label;
  final double size;

  /// Fades out once a seal sits on it.
  final bool used;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: used ? 0 : 1,
    duration: context.motion(const Duration(milliseconds: 260)),
    child: _spot(),
  );

  Widget _spot() => CustomPaint(
    painter: _SpotPainter(),
    child: SizedBox.square(
      dimension: size,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          // The circle does not grow with the text, so a long word would
          // break in the middle.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.08,
            child: Text(label, textAlign: TextAlign.center, style: T.tiny.tint(Hues.slipInkSoft)),
          ),
        ),
      ),
    ),
  );
}

class _SpotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = Hues.slipInk.withValues(alpha: .32);
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 3);
    const n = 40;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(r, i / n * 2 * math.pi, .08, false, p);
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) => false;
}
