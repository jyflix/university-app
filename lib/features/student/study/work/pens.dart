import 'dart:math' as math;

import '../../../../core/core.dart';
import '../arrives.dart';

/// Time left as a pencil that gets shorter the more of the line is written.
class PencilTimer extends StatefulWidget {
  const PencilTimer({super.key, required this.left, required this.tone});

  /// Share of the time that is left, 0 to 1.
  final double left;
  final Color tone;

  @override
  State<PencilTimer> createState() => _PencilTimerState();
}

class _PencilTimerState extends State<PencilTimer> with Arrives {
  bool _writes = false;

  @override
  void arrived() => setState(() => _writes = true);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: _writes ? widget.left : 1),
        duration: context.motion(const Duration(milliseconds: 1100)),
        curve: Moves.inOut,
        builder: (context, v, _) => CustomPaint(size: const Size(double.infinity, 22), painter: _PencilPainter(v, widget.tone, context.hues.inkFaint)),
      );
}

class _PencilPainter extends CustomPainter {
  _PencilPainter(this.left, this.tone, this.lead);
  final double left;
  final Color tone;
  final Color lead;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width;
    final tip = (w - 46) * (1 - left);
    // What has been written so far.
    final line = Path()..moveTo(0, h * .62);
    for (var x = 0.0; x <= tip; x += 4) {
      line.lineTo(x, h * .62 + math.sin(x * .21) * 1.3 + math.sin(x * .07) * 1.1);
    }
    canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..color = lead);
    final top = h * .5 - 7, bottom = h * .5 + 7;
    final wood = tip + 17;
    Paint fill(Color c) => Paint()..color = c;
    canvas
      ..drawPath(Path()..addPolygon([Offset(tip, h * .5), Offset(wood, top), Offset(wood, bottom)], true), fill(const Color(0xFFF0CF9B)))
      ..drawPath(Path()..addPolygon([Offset(tip, h * .5), Offset(tip + 6, h * .5 - 2.5), Offset(tip + 6, h * .5 + 2.5)], true), fill(const Color(0xFF2B2438)))
      ..drawRect(Rect.fromLTRB(wood, top, w - 15, bottom), fill(tone))
      ..drawRect(Rect.fromLTRB(wood, top, w - 15, top + 4.4), fill(Color.lerp(tone, Colors.white, .3)!))
      ..drawRect(Rect.fromLTRB(wood, bottom - 4.4, w - 15, bottom), fill(Color.lerp(tone, const Color(0xFF1C1030), .22)!))
      ..drawRect(Rect.fromLTRB(w - 15, top - .5, w - 9, bottom + .5), fill(const Color(0xFFC9C2D4)))
      ..drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(w - 9, top, w, bottom), topRight: const Radius.circular(4), bottomRight: const Radius.circular(4)), fill(const Color(0xFFF08A8A)));
  }

  @override
  bool shouldRepaint(_PencilPainter old) => old.left != left || old.tone != tone || old.lead != lead;
}

/// A score in red pen. The ring draws itself around it.
class RedMark extends StatelessWidget {
  const RedMark({super.key, required this.score, required this.of});
  final int score;
  final int of;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: context.motion(const Duration(milliseconds: 1300)),
        curve: const Interval(.25, 1, curve: Curves.easeInOutCubic),
        builder: (context, t, child) => CustomPaint(foregroundPainter: _RingPainter(t), child: Opacity(opacity: (t * 5).clamp(0, 1), child: child)),
        child: Semantics(
          label: '$score out of $of',
          child: ExcludeSemantics(
            child: SizedBox(
              width: 108,
              height: 84,
              child: Center(
                child: Transform.rotate(
                  angle: -.05,
                  child: Text.rich(
                    TextSpan(children: [TextSpan(text: '$score', style: T.figureLarge.size(36)), TextSpan(text: ' / $of', style: T.figure.size(19))]),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(color: Hues.stampRed),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final c = size.center(Offset.zero);
    final p = Path();
    const n = 70;
    for (var i = 0; i <= n * t; i++) {
      final k = i / n;
      final a = -2.3 + k * 2 * math.pi * 1.14;
      final o = c + Offset(math.cos(a) * size.width * (.45 + .035 * k), math.sin(a) * size.height * (.42 + .06 * k)) + Offset(math.sin(k * 9) * 1.2, 0);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Hues.stampRed);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}

/// Words that are written letter by letter, in red pen.
class PenLine extends StatelessWidget {
  const PenLine(this.words, {super.key});
  final String words;

  /// The last word never stands alone on a line.
  String get text => words.replaceFirst(RegExp(r' (?=\S+$)'), '\u00A0');

  @override
  Widget build(BuildContext context) => Semantics(
        label: words,
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(Duration(milliseconds: 900 + text.length * 22)),
            curve: Interval(900 / (900 + text.length * 22), 1),
            builder: (context, t, _) {
              final n = (text.length * t).round();
              return Text.rich(
                TextSpan(children: [
                  TextSpan(text: text.substring(0, n)),
                  // Keeps its place, so the lines do not jump.
                  TextSpan(text: text.substring(n), style: const TextStyle(color: Colors.transparent)),
                ]),
                style: T.lead.size(17.5).weight(560).width(92).tint(Hues.stampRed),
              );
            },
          ),
        ),
      );
}
