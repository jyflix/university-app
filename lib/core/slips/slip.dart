import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';

import '../campus/store.dart' show Dice;
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';

/// The coloured papers of a university office. Each kind of slip keeps its
/// colour in every role, so people learn to spot it.
enum Paper {
  /// Hostel slips: outpasses and requests for a bed.
  canary(Color(0xFFFFE079)),

  /// Canteen tokens.
  pink(Color(0xFFFFC3D3)),

  /// Library slips and medical notes.
  mint(Color(0xFFBCE9CF)),

  /// Fee bills.
  sky(Color(0xFFC2DDFA)),

  /// Files, registers, job cards and leave requests.
  buff(Color(0xFFEDD6A8)),

  /// Letters, certificates, hall tickets and receipts.
  white(Color(0xFFFFFFFF)),

  /// Visitor passes, event tickets, parcels and bus rides.
  lilac(Color(0xFFDBD0F8));

  const Paper(this.day);
  final Color day;

  /// The colour to paint with: [day], or a slightly darker one in the dark theme.
  Color of(BuildContext context) =>
      context.hues.dark ? Color.lerp(day, const Color(0xFF2A2036), .1)! : day;
}

/// The shape of the top or bottom edge of a [Slip].
enum SlipEdge {
  /// Cut by a machine.
  plain,

  /// Perforated, with a round notch in each corner. Where a slip has a stub, two
  /// such edges meet.
  cut,

  /// Torn off a roll.
  zigzag,
}

/// A piece of coloured paper. Everything on campus that needs a decision is
/// one of these. Text on it is always dark, in both themes.
///
/// Every role that touches a form of the university shows the same widget, such
/// as an [OutpassSlip], so a mark made by one person is seen by the next.
class Slip extends StatelessWidget {
  const Slip({
    super.key,
    required this.paper,
    required this.child,
    this.top = SlipEdge.plain,
    this.bottom = SlipEdge.plain,
    this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 18),
    this.lift = 1,
    this.lines = false,
  });

  final Paper paper;
  final Widget child;
  final SlipEdge top;
  final SlipEdge bottom;
  final EdgeInsets padding;

  /// How far it floats above the desk. 0 lies flat, 1 is normal, 2 is held.
  final double lift;

  /// Faint ruled lines, like a register.
  final bool lines;

  /// Room inside a small slip. The full forms start at the same corner, so the
  /// heading stays where it is while one grows into the other.
  static const small = EdgeInsets.fromLTRB(18, 14, 18, 16);

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SlipPainter(paper.of(context), top, bottom, lift, lines),
    child: Padding(
      padding: padding,
      child: DefaultTextStyle.merge(style: T.body.tint(Hues.slipInk), child: child),
    ),
  );
}

/// The outline of a slip of this [size]. [corner] is the radius of its round
/// corners, [notch] that of the notches at a [SlipEdge.cut].
Path slipPath(
  Size size, {
  SlipEdge top = SlipEdge.plain,
  SlipEdge bottom = SlipEdge.plain,
  double corner = 5,
  double notch = 8,
}) {
  final w = size.width, h = size.height;
  final p = Path();
  switch (top) {
    case SlipEdge.plain:
      p
        ..moveTo(0, corner)
        ..arcToPoint(Offset(corner, 0), radius: Radius.circular(corner))
        ..lineTo(w - corner, 0)
        ..arcToPoint(Offset(w, corner), radius: Radius.circular(corner));
    case SlipEdge.cut:
      p
        ..moveTo(0, notch)
        ..arcToPoint(Offset(notch, 0), radius: Radius.circular(notch), clockwise: false)
        ..lineTo(w - notch, 0)
        ..arcToPoint(Offset(w, notch), radius: Radius.circular(notch), clockwise: false);
    case SlipEdge.zigzag:
      final n = math.max(6, (w / 9).round());
      p.moveTo(0, 5);
      for (var i = 0; i < n; i++) {
        p
          ..lineTo(w * (i + .5) / n, 0)
          ..lineTo(w * (i + 1) / n, 5);
      }
  }
  switch (bottom) {
    case SlipEdge.plain:
      p
        ..lineTo(w, h - corner)
        ..arcToPoint(Offset(w - corner, h), radius: Radius.circular(corner))
        ..lineTo(corner, h)
        ..arcToPoint(Offset(0, h - corner), radius: Radius.circular(corner));
    case SlipEdge.cut:
      p
        ..lineTo(w, h - notch)
        ..arcToPoint(Offset(w - notch, h), radius: Radius.circular(notch), clockwise: false)
        ..lineTo(notch, h)
        ..arcToPoint(Offset(0, h - notch), radius: Radius.circular(notch), clockwise: false);
    case SlipEdge.zigzag:
      final n = math.max(6, (w / 9).round());
      p.lineTo(w, h - 5);
      for (var i = n; i > 0; i--) {
        p
          ..lineTo(w * (i - .5) / n, h)
          ..lineTo(w * (i - 1) / n, h - 5);
      }
  }
  return p..close();
}

class _SlipPainter extends CustomPainter {
  const _SlipPainter(this.color, this.top, this.bottom, this.lift, this.lines);
  final Color color;
  final SlipEdge top;
  final SlipEdge bottom;
  final double lift;
  final bool lines;

  static const _shade = Color(0xFF1C1030);

  @override
  void paint(Canvas canvas, Size size) {
    final path = slipPath(size, top: top, bottom: bottom);
    if (lift > 0) _shadows(canvas, size);
    canvas
      ..drawPath(path, Paint()..color = color)
      ..save()
      ..clipPath(path);

    // Paper is never perfectly even: a few fibres, some dark and some light.
    final dark = Path(), light = Path();
    final d = Dice(size.width.round() * 3 + size.height.round());
    final n = (size.width * size.height / 2600).clamp(8, 70).round();
    for (var i = 0; i < n; i++) {
      final x = d.unit() * size.width, y = d.unit() * size.height;
      final a = d.unit() * math.pi;
      final len = 3 + d.unit() * 7;
      (i.isEven ? dark : light)
        ..moveTo(x, y)
        ..relativeLineTo(math.cos(a) * len, math.sin(a) * len);
    }
    final fibre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(dark, fibre..color = const Color(0xFF3A2416).withValues(alpha: .05))
      ..drawPath(light, fibre..color = const Color(0xFFFFFFFF).withValues(alpha: .28));
    if (lines) {
      final rules = Path();
      for (var y = 34.0; y < size.height; y += 24) {
        rules
          ..moveTo(0, y)
          ..relativeLineTo(size.width, 0);
      }
      canvas.drawPath(
        rules,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF3B2B6B).withValues(alpha: .1)
          ..strokeWidth = 1,
      );
    }
    if (bottom == SlipEdge.cut) _perforation(canvas, size.width, size.height);
    if (top == SlipEdge.cut) _perforation(canvas, size.width, 0);
    canvas.restore();
  }

  /// Two shadows: a wide soft one, and a close one where the paper touches the
  /// desk. Both are drawn from simple rectangles, which are quick to blur. The
  /// real outline would be blurred anew on every frame in which anything on the
  /// screen moves.
  void _shadows(Canvas canvas, Size size) {
    const corner = 5.0, notch = 8.0;
    final w = size.width, h = size.height;
    final first = top == SlipEdge.cut, last = bottom == SlipEdge.cut;
    final close = Paint()
      ..color = _shade.withValues(alpha: .13)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
    // How much shorter the shadow is at an edge. Between the teeth of a torn
    // one there is no paper to cast any.
    double less(SlipEdge edge, {double cut = 0, double teeth = 2.5}) => switch (edge) {
      SlipEdge.plain => 0,
      SlipEdge.cut => cut,
      SlipEdge.zigzag => teeth,
    };
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          7 * lift + less(top),
          w,
          h + 7 * lift - less(bottom),
          Radius.circular(first || last ? notch * 1.4 : corner),
        ),
        Paint()
          ..color = _shade.withValues(alpha: .11)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 * lift),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          1 + less(top, cut: notch, teeth: 3.5),
          w,
          1 + h - less(bottom, cut: notch, teeth: 3.5),
          Radius.circular(first && last ? 0 : corner),
        ),
        close,
      );
    // The strip between the notches. The notches themselves cast no shadow.
    if (first || last) {
      canvas.drawRect(
        Rect.fromLTRB(notch, first ? 1 : h / 2, w - notch, last ? 1 + h : h / 2),
        close,
      );
    }
  }

  void _perforation(Canvas canvas, double w, double y) {
    final dashes = Path();
    for (var x = 14.0; x < w - 12; x += 8) {
      dashes
        ..moveTo(x, y)
        ..relativeLineTo(3.4, 0);
    }
    canvas.drawPath(
      dashes,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF241C30).withValues(alpha: .34)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SlipPainter old) =>
      old.color != color ||
      old.lift != lift ||
      old.top != top ||
      old.bottom != bottom ||
      old.lines != lines;
}

/// Heading of a printed form: what it is on the left, its number on the right.
class SlipHead extends StatelessWidget {
  const SlipHead({super.key, required this.title, this.number, this.issuer});
  final String title;
  final String? number;

  /// Who prints this form.
  final String? issuer;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: T.heading.width(88).weight(760).tint(Hues.slipInk)),
            if (issuer != null) Text(issuer!, style: T.tiny.tint(Hues.slipInkSoft)),
          ],
        ),
      ),
      if (number != null) ...[
        const SizedBox(width: 12),
        Text(number!, style: T.figureSmall.tint(Hues.stampRed).size(16)),
      ],
    ],
  );
}

/// A filled-in blank on a form: small label, value, dotted line.
class SlipField extends StatelessWidget {
  const SlipField(
    this.label,
    this.value, {
    super.key,
    this.strong = false,
    this.maxLines = 2,
    this.fit = false,
  });
  final String label;
  final String value;
  final bool strong;
  final int maxLines;

  /// Shrinks a long value to keep it on one line. For dates and times.
  final bool fit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: T.tiny.tint(Hues.slipInkSoft)),
      const SizedBox(height: 1),
      if (fit)
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _value(1))
      else
        _value(maxLines),
      const SizedBox(height: 4),
      const DottedRule(),
    ],
  );

  Widget _value(int lines) => Text(
    value,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: (strong ? T.lead.weight(700) : T.body.weight(560)).tint(Hues.slipInk),
  );
}

/// The dotted line of a printed form, as wide as the space it gets.
class DottedRule extends StatelessWidget {
  const DottedRule({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(double.infinity, 1.4), painter: _DotsPainter());
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final dots = Paint()
      ..color = const Color(0x66241C30)
      ..strokeWidth = 1.24
      ..strokeCap = StrokeCap.round;
    canvas.drawPoints(PointMode.points, [
      for (var x = .7; x < size.width; x += 4) Offset(x, .7),
    ], dots);
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}

/// A slip in two parts. When [torn] turns true the stub rips away and falls,
/// and then [onTorn] is called.
class TearSlip extends StatefulWidget {
  const TearSlip({
    super.key,
    required this.paper,
    required this.body,
    required this.stub,
    this.torn = false,
    this.onTorn,
    this.top = SlipEdge.plain,
  });
  final Paper paper;
  final Widget body;
  final Widget stub;
  final bool torn;
  final VoidCallback? onTorn;
  final SlipEdge top;

  @override
  State<TearSlip> createState() => _TearSlipState();
}

class _TearSlipState extends State<TearSlip> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
    value: widget.torn ? 1 : 0,
  );

  @override
  void didUpdateWidget(TearSlip old) {
    super.didUpdateWidget(old);
    if (widget.torn == old.torn) return;
    if (!widget.torn) {
      _c.value = 0;
    } else if (context.calm) {
      _c.value = 1;
      afterFrame(this, widget.onTorn);
    } else {
      Buzz.tap(context);
      _c.forward(from: 0).whenComplete(() => widget.onTorn?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final t = _c.value;
      // Rip from the left edge, then let go.
      final rip = Curves.easeInOut.transform((t / .36).clamp(0, 1));
      final fall = Curves.easeIn.transform(((t - .3) / .7).clamp(0, 1));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Slip(
            paper: widget.paper,
            top: widget.top,
            bottom: SlipEdge.cut,
            padding: Slip.small,
            child: widget.body,
          ),
          if (t < 1)
            Opacity(
              opacity: 1 - Curves.easeIn.transform(((t - .72) / .28).clamp(0, 1)),
              child: Transform.translate(
                offset: Offset(-26 * fall, 6 * rip + 230 * fall),
                child: Transform.rotate(
                  alignment: Alignment.topRight,
                  angle: -.075 * rip - .5 * fall,
                  child: Slip(
                    paper: widget.paper,
                    top: SlipEdge.cut,
                    padding: Slip.small,
                    child: widget.stub,
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Feeds its child out of a slot, line by line, like a till receipt. Then
/// [onDone] is called.
class PrintOut extends StatefulWidget {
  const PrintOut({
    super.key,
    required this.child,
    this.play = true,
    this.onDone,
    this.duration = const Duration(milliseconds: 1500),
  });
  final Widget child;
  final bool play;
  final VoidCallback? onDone;
  final Duration duration;

  @override
  State<PrintOut> createState() => _PrintOutState();
}

class _PrintOutState extends State<PrintOut> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybePlay();
  }

  @override
  void didUpdateWidget(PrintOut old) {
    super.didUpdateWidget(old);
    _maybePlay();
  }

  void _maybePlay() {
    if (_begun || !widget.play) return;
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

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) {
      const lines = 9;
      final x = _c.value * lines;
      final step = (x.floor() + Curves.easeOutCubic.transform(x - x.floor())) / lines;
      return ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: step.clamp(0.0, 1.0),
          child: child,
        ),
      );
    },
  );
}
