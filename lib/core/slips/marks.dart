import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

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
  const RubberStamp(this.text, {super.key, this.sub, this.color = Hues.stampInk, this.size = 24, this.angle = -.12}) : rim = null;

  const RubberStamp.round(this.text, {super.key, required String this.rim, this.sub, this.color = Hues.stampInk, this.size = 108, this.angle = -.2});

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
    final painter = rim == null ? _BoxStampPainter(text, sub, color, size) : _RoundStampPainter(text, rim!, sub, color);
    final area = rim == null ? _BoxStampPainter.measure(text, sub, size) : Size.square(size);
    return Semantics(
      label: 'Stamped: $text${sub == null ? '' : ', $sub'}',
      child: Transform.rotate(angle: angle, child: RepaintBoundary(child: CustomPaint(size: area, painter: painter))),
    );
  }
}

TextPainter _line(String s, double size, Color color, {double weight = 780, double width = 82, double track = .6}) => TextPainter(
      text: TextSpan(text: s, style: T.style(size, weight, width: width, height: 1, track: track, tabular: true).tint(color)),
      textDirection: TextDirection.ltr,
    )..layout();

/// Wears the ink away in places, the way a real stamp prints.
void _inked(Canvas canvas, Size size, int seed, void Function() draw) {
  final area = (Offset.zero & size).inflate(6);
  canvas.saveLayer(area, Paint());
  draw();
  final d = Dice(seed);
  final gap = Paint()..blendMode = BlendMode.dstOut;
  final n = (size.width * size.height / 42).clamp(30, 420).round();
  for (var i = 0; i < n; i++) {
    gap.color = const Color(0xFF000000).withValues(alpha: .25 + d.unit() * .6);
    canvas.drawCircle(Offset(d.unit() * size.width, d.unit() * size.height), .35 + d.unit() * d.unit() * 1.9, gap);
  }
  // One side always presses lighter.
  final a = d.unit() * 2 * math.pi;
  final c = size.center(Offset.zero);
  final r = size.longestSide * .62;
  gap
    ..shader = ui.Gradient.linear(c + Offset(math.cos(a), math.sin(a)) * r, c - Offset(math.cos(a), math.sin(a)) * r,
        [const Color(0x66000000), const Color(0x00000000)], const [0, .55])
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
    return Size(math.max(a.width, b?.width ?? 0) + size * 1.1, a.height + (b == null ? 0 : b.height + size * .1) + size * .72);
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
        canvas.drawRRect(RRect.fromRectAndRadius(box.deflate(size * .15), Radius.circular(size * .14)), frame..strokeWidth = size * .035);
        final a = _line(text, size, ink);
        final b = sub == null ? null : _line(sub!, size * .48, ink, weight: 680);
        final h = a.height + (b == null ? 0 : b.height + size * .1);
        a.paint(canvas, Offset((area.width - a.width) / 2, (area.height - h) / 2 + size * .04));
        b?.paint(canvas, Offset((area.width - b.width) / 2, (area.height - h) / 2 + a.height + size * .12));
      });

  @override
  bool shouldRepaint(_BoxStampPainter old) => old.text != text || old.sub != sub || old.color != color || old.size != size;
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
        final glyphs = [for (final ch in letters) _line(ch, r * .215, ink, weight: 740, width: 90, track: 0)];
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
      i == 0 ? p.moveTo(math.cos(a) * d, math.sin(a) * d) : p.lineTo(math.cos(a) * d, math.sin(a) * d);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(_RoundStampPainter old) => old.text != text || old.sub != sub || old.rim != rim || old.color != color;
}

/// Brings a stamp down on its child. When [down] turns true the stamp drops,
/// hits, and the paper jumps. If [down] is true from the start it is just there.
class Stamped extends StatefulWidget {
  const Stamped({super.key, required this.down, this.says, this.newest = true, required this.stamp, required this.child, this.at = const Alignment(.8, .6), this.corner, this.spot});
  final bool down;

  /// What the stamp says, for a paper that is stamped more than once. When this
  /// changes, the next stamp falls.
  final Object? says;

  /// Whether nothing has been marked on the paper after it. The newest mark is
  /// made again on a [Fresh] page.
  final bool newest;
  final Widget stamp;
  final Widget child;

  /// Where the stamp lands on the child.
  final Alignment at;

  /// Exact distance of the stamp from the right and bottom edges. Use it with
  /// a [StampSpot] in the form, so ink never covers writing.
  final Offset? corner;

  /// Where the middle of the stamp lands, as a share of the child's width and
  /// height. Ink that misses the paper is not seen.
  final Offset? spot;

  @override
  State<Stamped> createState() => _StampedState();
}

class _StampedState extends State<Stamped> with SingleTickerProviderStateMixin, FreshMark {
  @override
  AnimationController get mark => _c;
  @override
  bool get newest => widget.down && widget.newest;

  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: widget.down ? 1 : 0)..addListener(_watch);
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
        child: Transform.scale(scale: ui.lerpDouble(2.7, .96, drop)! + .04 * Curves.easeOut.transform(after), child: widget.stamp),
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
                            child: CustomSingleChildLayout(delegate: _SpotLayout(spot), child: _falling(t, drop, after)),
                          ),
                        ),
                      )
                    else if (widget.corner case final corner?)
                      Positioned(right: corner.dx, bottom: corner.dy, child: IgnorePointer(child: _falling(t, drop, after)))
                    else
                      Positioned.fill(child: IgnorePointer(child: Align(alignment: widget.at, child: _falling(t, drop, after)))),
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
  Offset getPositionForChild(Size size, Size child) => Offset(size.width * spot.dx, size.height * spot.dy) - child.center(Offset.zero);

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
              child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.08, child: Text(label, textAlign: TextAlign.center, style: T.tiny.tint(Hues.slipInkSoft))),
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

/// A handwritten signature made up from [name]. It writes itself when [signed]
/// turns true.
class Signature extends StatefulWidget {
  const Signature(this.name, {super.key, this.signed = true, this.color = const Color(0xFF1B2E8A), this.size = const Size(132, 44), this.onDone});
  final String name;
  final bool signed;
  final Color color;
  final Size size;
  final VoidCallback? onDone;

  @override
  State<Signature> createState() => _SignatureState();
}

class _SignatureState extends State<Signature> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150), value: widget.signed ? 1 : 0);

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
        child: CustomPaint(size: widget.size, painter: _SignaturePainter(widget.name, _c, widget.color)),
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
          ..cubicTo(x + step * .2, base - h * .72, x + step * 1.5, base - h * .78, x + step * 1.1, base - h * .1)
          ..cubicTo(x + step * .8, base + h * .3, x - step * .6, base + h * .16, x + step * .5, base - h * .12);
      case 1:
        p
          ..moveTo(x + step * 1.3, base - h * .5)
          ..cubicTo(x + step * .7, base - h * .74, x - step * .5, base - h * .56, x + step * .3, base - h * .3)
          ..cubicTo(x + step * 1.7, base - h * .12, x + step * .9, base + h * .16, x - step * .2, base - h * .04);
      case 2:
        p
          ..moveTo(x + step * .2, base)
          ..cubicTo(x + step * .4, base - h * .5, x + step * .6, base - h * .84, x + step * .9, base - h * .58)
          ..cubicTo(x + step * 1.1, base - h * .3, x + step * 1.0, base - h * .1, x + step * 1.2, base)
          ..cubicTo(x + step * .9, base - h * .3, x - step * .1, base - h * .34, x + step * .5, base - h * .2);
      default:
        p
          ..moveTo(x + step * .5, base - h * .6)
          ..cubicTo(x + step * .3, base - h * .2, x + step * .4, base + h * .1, x + step * .2, base)
          ..cubicTo(x - step * .4, base - h * .3, x + step * .3, base - h * .86, x + step * 1.3, base - h * .56)
          ..cubicTo(x + step * 1.6, base - h * .3, x + step * .9, base - h * .22, x + step * .5, base - h * .26);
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
        ..cubicTo(x + lean * .4, base - up * .4, x + lean + step * .3, base - up * 1.1, x + lean * .8, base - up)
        ..cubicTo(x + lean * .3, base - up * .5, x + step * .35, base + down, x + step, base - h * .02);
      x += step;
    }
    if (d.chance(.6)) {
      // A flourish back under the name.
      p
        ..cubicTo(x + step * .8, base - h * .2, x + step * 1.6, base - h * .02, x + step * .4, base + h * .16)
        ..quadraticBezierTo(size.width * .42, base + h * .3, size.width * .16, base + h * .2);
    } else {
      p.cubicTo(x + step * .6, base - h * .34, x + step * 1.2, base - h * .1, x + step * 1.9, base - h * .22);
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

/// A conductor's punch: a hole through the slip, with the time beside it.
class Punch extends StatefulWidget {
  const Punch({super.key, required this.label, required this.time, required this.through, this.newest = true, this.size = 26});
  final String label;

  /// Null while the hole has not been made.
  final String? time;

  /// Colour of whatever is behind the paper.
  final Color through;

  /// See [Stamped.newest].
  final bool newest;
  final double size;

  @override
  State<Punch> createState() => _PunchState();
}

class _PunchState extends State<Punch> with SingleTickerProviderStateMixin, FreshMark {
  @override
  AnimationController get mark => _c;
  @override
  bool get newest => widget.time != null && widget.newest;

  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: widget.time == null ? 0 : 1);

  @override
  void didUpdateWidget(Punch old) {
    super.didUpdateWidget(old);
    if ((widget.time == null) == (old.time == null)) return;
    if (widget.time == null) {
      _c.value = 0;
    } else if (context.calm) {
      _c.value = 1;
    } else {
      Buzz.thud(context);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.time == null ? '${widget.label}: not yet' : '${widget.label}: ${widget.time}',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(animation: _c, builder: (_, _) => CustomPaint(size: Size.square(widget.size), painter: _PunchPainter(_c.value, widget.through))),
          const SizedBox(width: 9),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(widget.label, style: T.tiny.tint(Hues.slipInkSoft)),
              Text(widget.time ?? 'Not yet', style: T.figureSmall.tint(widget.time == null ? Hues.slipInkSoft : Hues.slipInk)),
            ]),
          ),
        ]),
      );
}

class _PunchPainter extends CustomPainter {
  _PunchPainter(this.t, this.through);
  final double t;
  final Color through;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    if (t < 1) {
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Hues.slipInk.withValues(alpha: .45 * (1 - t));
      for (var i = 0; i < 14; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), i / 14 * 2 * math.pi, .25, false, dash);
      }
    }
    if (t == 0) return;
    final cut = Curves.easeOutBack.transform((t / .4).clamp(0, 1));
    canvas
      ..drawCircle(c, r * cut, Paint()..color = through)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r * cut)))
      // The paper's own thickness, seen from above.
      ..drawCircle(
          c + const Offset(0, 2),
          r * cut,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFF1C1030).withValues(alpha: .28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6))
      ..restore();
    if (t < 1) {
      final f = Curves.easeIn.transform(t);
      canvas
        ..save()
        ..translate(c.dx + 9 * t, c.dy + 44 * f)
        ..rotate(t * 4)
        ..scale(1, math.cos(t * 7).abs().clamp(.2, 1))
        ..drawCircle(Offset.zero, r * .92, Paint()..color = const Color(0xFFFFE79A).withValues(alpha: 1 - f))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PunchPainter old) => old.t != t || old.through != through;
}

/// Opens like a letter folded in three.
class Unfold extends StatefulWidget {
  const Unfold({super.key, required this.child, this.duration = const Duration(milliseconds: 950), this.onDone});
  final Widget child;
  final Duration duration;
  final VoidCallback? onDone;

  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  bool _begun = false;

  /// What lives in the letter goes on when the last fold is open.
  final _letter = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (context.calm) {
      _c.value = 1;
      afterFrame(this, widget.onDone);
    } else {
      _c.forward().whenComplete(() => widget.onDone?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// How much of its height a flap shows on its way down, so that it pushes
  /// along what follows instead of lying under it.
  static double _seen(double open) {
    if (open >= 1) return 1;
    final up = (1 - open) * math.pi / 2;
    return (math.cos(up) / (1 - .16 * math.sin(up))).clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final letter = KeyedSubtree(key: _letter, child: widget.child);
          if (_c.isCompleted) return letter;
          final a = Curves.easeOutCubic.transform((_c.value / .55).clamp(0, 1));
          final b = Curves.easeOutBack.transform(((_c.value - .38) / .62).clamp(0, 1));
          Widget third(int i) => ClipRect(child: Align(alignment: Alignment(0, -1.0 + i), heightFactor: 1 / 3, child: i == 0 ? letter : widget.child));
          Widget flap(int i, double open, Widget child) => Align(
                alignment: Alignment.topCenter,
                heightFactor: _seen(open),
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0011)
                    ..rotateX(-(1 - open) * math.pi / 2),
                  child: Stack(children: [
                    child,
                    Positioned.fill(child: IgnorePointer(child: ColoredBox(color: const Color(0xFF1C1030).withValues(alpha: .3 * (1 - open).clamp(0, 1))))),
                  ]),
                ),
              );
          return ExcludeSemantics(
            child: Column(mainAxisSize: MainAxisSize.min, children: [third(0), if (a > 0) flap(1, a, third(1)), if (b > 0) flap(2, b, third(2))]),
          );
        },
      );
}

/// A scannable code with soft modules, drawn in ink on paper.
class CodeSquare extends StatelessWidget {
  const CodeSquare(this.data, {super.key, this.size = 148, this.color = Hues.slipInk});
  final String data;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Code $data',
        child: RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _CodePainter(data, color))),
      );
}

class _CodePainter extends CustomPainter {
  _CodePainter(this.data, this.color);
  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final code = QrCode(payload: QrPayload.fromString(data));
    final image = QrImage(code);
    final n = image.moduleCount;
    final u = size.width / n;
    final ink = Paint()..color = color;
    // One path: drawn one by one, neighbours would show hairlines between them.
    final all = Path();
    bool corner(int r, int c) => (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);
    bool on(int r, int c) => r >= 0 && c >= 0 && r < n && c < n && !corner(r, c) && image.isDark(r, c);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (!on(r, c)) continue;
        final cell = Rect.fromLTWH(c * u, r * u, u, u);
        // Neighbours melt together; loose ends stay round.
        final round = Radius.circular(u * .5);
        all.addRRect(
            RRect.fromRectAndCorners(cell.inflate(.12),
                topLeft: on(r - 1, c) || on(r, c - 1) ? Radius.zero : round,
                topRight: on(r - 1, c) || on(r, c + 1) ? Radius.zero : round,
                bottomLeft: on(r + 1, c) || on(r, c - 1) ? Radius.zero : round,
                bottomRight: on(r + 1, c) || on(r, c + 1) ? Radius.zero : round));
      }
    }
    canvas.drawPath(all, ink);
    for (final (r, c) in [(0, 0), (0, n - 7), (n - 7, 0)]) {
      final o = Rect.fromLTWH(c * u, r * u, u * 7, u * 7);
      canvas
        ..drawDRRect(RRect.fromRectAndRadius(o, Radius.circular(u * 2.2)), RRect.fromRectAndRadius(o.deflate(u), Radius.circular(u * 1.3)), ink)
        ..drawRRect(RRect.fromRectAndRadius(o.deflate(u * 2), Radius.circular(u * .95)), ink);
    }
  }

  @override
  bool shouldRepaint(_CodePainter old) => old.data != data || old.color != color;
}

/// Bars like the ones on a till receipt. Decorative.
class BarStrip extends StatelessWidget {
  const BarStrip(this.data, {super.key, this.height = 34, this.color = Hues.slipInk});
  final String data;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size(double.infinity, height), painter: _BarsPainter(data, color)));
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.data, this.color);
  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final d = Dice(stableHash(data));
    final ink = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + d.next(3) * 1.1;
      if (x + w > size.width) break;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), ink);
      x += w + 1.3 + d.next(3) * 1.1;
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.data != data || old.color != color;
}
