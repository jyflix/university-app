import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../campus/work.dart';
import '../design/hues.dart';
import '../design/type.dart';
import '../fmt.dart';
import '../motion/motion.dart';
import 'slip.dart';
import 'stamps.dart';

/// An assignment on paper: the task, what was handed in, and the marks of the
/// teacher in red pen.
class AssignmentSlip extends StatelessWidget {
  const AssignmentSlip(this.work, {super.key, this.handed});
  final Assignment work;
  final Submission? handed;

  @override
  Widget build(BuildContext context) {
    final late = handed == null ? null : work.lateAt(handed!.at);
    return Slip(
      paper: Paper.white,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SlipHead(
            title: 'Assignment',
            number: '${work.points} marks',
            issuer: 'Set ${Fmt.date(work.postedAt)}',
          ),
          const SizedBox(height: 14),
          Text(work.brief, style: T.body.size(17).tint(Hues.slipInk)),
          if (handed case final s? when s.fileName.isNotEmpty) ...[
            const SizedBox(height: 18),
            const DottedRule(),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.attach_file_rounded, size: 20, color: Hues.slipInkSoft),
                const SizedBox(width: 6),
                Expanded(child: Text(s.fileName, style: T.body.weight(600).tint(Hues.slipInk))),
                if (late != null) ...[
                  const SizedBox(width: 10),
                  RubberStamp(late.toUpperCase(), color: Hues.stampRed, size: 14, angle: -.06),
                ],
              ],
            ),
            if (s.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 26, top: 2),
                child: Text(s.note, style: T.small.tint(Hues.slipInkSoft)),
              ),
          ],
          if (handed?.score case final score?) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: (handed!.feedback ?? '').isEmpty
                      ? const SizedBox()
                      : PenLine(handed!.feedback!),
                ),
                const SizedBox(width: 12),
                RedMark(key: ValueKey(score), score: score, of: work.points),
              ],
            ),
          ],
        ],
      ),
    );
  }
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
    builder: (context, t, child) => CustomPaint(
      foregroundPainter: _RingPainter(t),
      child: Opacity(opacity: (t * 5).clamp(0, 1), child: child),
    ),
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
                TextSpan(
                  children: [
                    TextSpan(text: '$score', style: T.figureLarge.size(36)),
                    TextSpan(text: ' / $of', style: T.figure.size(19)),
                  ],
                ),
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
      final o =
          c +
          Offset(
            math.cos(a) * size.width * (.45 + .035 * k),
            math.sin(a) * size.height * (.42 + .06 * k),
          ) +
          Offset(math.sin(k * 9) * 1.2, 0);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Hues.stampRed,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}

/// Words that are written letter by letter, in red pen.
class PenLine extends StatelessWidget {
  const PenLine(this.words, {super.key});
  final String words;

  /// The words, with the last two tied together, so that the last one never
  /// stands alone on a line.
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
            TextSpan(
              children: [
                TextSpan(text: text.substring(0, n)),
                // The unwritten rest is there but invisible, so the lines do not
                // jump.
                TextSpan(
                  text: text.substring(n),
                  style: const TextStyle(color: Colors.transparent),
                ),
              ],
            ),
            style: T.lead.size(17.5).weight(560).width(92).tint(Hues.stampRed),
          );
        },
      ),
    ),
  );
}
