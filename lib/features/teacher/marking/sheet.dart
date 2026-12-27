import 'dart:math' as math;

import '../../../core/core.dart';

/// Red pen, readable on white paper.
const redPen = Hues.stampRed;

/// What one student handed in: a sheet of their work, with the teacher's red
/// pen on it.
class WorkSheet extends StatelessWidget {
  const WorkSheet({
    super.key,
    required this.assignment,
    required this.submission,
    required this.person,
    this.score,
    this.feedback = '',
    this.ring = 0,
    this.lift = 1,
  });
  final Assignment assignment;
  final Submission submission;
  final Person person;
  final int? score;
  final String feedback;

  /// How much of the circle around the score has been drawn, 0 to 1.
  final double ring;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final late = assignment.lateAt(submission.at);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Slip(
        paper: Paper.white,
        lift: lift,
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FaceAvatar.of(person, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: T.lead.size(18).weight(720).tint(Hues.slipInk),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'In ${Fmt.ago(submission.at, now)}${late == null ? '' : ', $late'}',
                        style: T.small.weight(540).tint(late == null ? Hues.slipInkSoft : redPen),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _Score(score, assignment.points, ring),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.attach_file_rounded, size: 17, color: Hues.slipInkSoft),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    submission.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.weight(600).tint(Hues.slipInk),
                  ),
                ),
                // There is no real file behind it, and the sheet says so.
                Text('Sample page', style: T.tiny.tint(Hues.slipInkSoft)),
              ],
            ),
            if (submission.note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '“${submission.note}”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.small.tint(Hues.slipInkSoft),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) {
                  // The foot of the page stays free for the teacher.
                  final lines = box.maxHeight > 200 ? 3 : 2;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _ScribblePainter(
                                stableHash(submission.fileName),
                                foot: 6 + lines * 26,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (feedback.isNotEmpty)
                        Positioned(
                          left: 38,
                          right: 6,
                          bottom: 6,
                          child: Transform.rotate(
                            angle: -.03,
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              feedback,
                              maxLines: lines,
                              overflow: TextOverflow.ellipsis,
                              style: T.lead.size(17.5).weight(600).width(92).tint(redPen),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The mark in the corner, circled in red once it is final.
class _Score extends StatelessWidget {
  const _Score(this.score, this.points, this.ring);
  final int? score;
  final int points;
  final double ring;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _RingPainter(ring),
    child: SizedBox(
      width: 84,
      height: 62,
      child: Center(
        child: score == null
            // The printed form waits for a number.
            ? Semantics(
                label: 'No mark yet, out of $points',
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 7),
                        child: SizedBox(width: 34, child: DottedRule()),
                      ),
                      const SizedBox(width: 2),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '/$points',
                          style: T.figureSmall.size(16).tint(Hues.slipInkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Transform.rotate(
                angle: -.06,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('$score', style: T.figure.size(36).tint(redPen)),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text('/$points', style: T.figureSmall.size(16).tint(redPen)),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

/// One quick turn of a red pen that overshoots its own start.
class _RingPainter extends CustomPainter {
  _RingPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final c = size.center(Offset.zero);
    final path = Path();
    const turns = 1.16;
    for (var i = 0; i <= 60; i++) {
      final k = i / 60 * t;
      final a = -2.3 + k * turns * math.pi * 2;
      final r = 1 + .1 * k + .03 * math.sin(k * 11);
      final o = c + Offset(math.cos(a) * size.width * .47 * r, math.sin(a) * size.height * .43 * r);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = redPen,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}

/// Lines of blue handwriting, too small to read. Every file has its own.
class _ScribblePainter extends CustomPainter {
  _ScribblePainter(this.seed, {required this.foot});
  final int seed;

  /// Nothing is written this close to the lower edge.
  final double foot;

  @override
  void paint(Canvas canvas, Size size) {
    final d = Dice(seed);
    final rule = Paint()
      ..color = const Color(0xFF9DB7E0).withValues(alpha: .5)
      ..strokeWidth = 1;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF2A3F9E).withValues(alpha: .62);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawLine(
        const Offset(26, 0),
        Offset(26, size.height),
        Paint()
          ..color = const Color(0xFFE58A8A)
          ..strokeWidth = 1.2,
      );
    const gap = 21.0;
    final written = ((size.height - foot - 16) / gap).floor() + 1;
    final sketch = 1 + d.next(3);
    final sketched = sketch + 4 <= written;
    var line = 0;
    for (var y = 16.0; y < size.height; y += gap, line++) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
      if (line >= written) continue;
      if (sketched && line >= sketch && line < sketch + 4) {
        if (line == sketch) {
          _sketch(canvas, Rect.fromLTWH(40, y + 3, size.width * .5, gap * 3.4), pen, d);
        }
        continue;
      }
      var x = 34.0 + (d.chance(.3) ? 18 : 0);
      final end = size.width * (.55 + d.unit() * .4);
      while (x < end) {
        final w = 12 + d.unit() * 34;
        final word = Path()..moveTo(x, y - 3);
        for (var k = x; k < x + w; k += 5) {
          final tall = d.chance(.22) ? 11 : 5.5;
          word.quadraticBezierTo(k + 1.6, y - 3 - tall, k + 5, y - 3 + d.unit() * 1.2);
        }
        canvas.drawPath(word, pen);
        x += w + 8;
      }
    }
    canvas.restore();
  }

  /// A small drawing between the lines: boxes in a row with links between them.
  void _sketch(Canvas canvas, Rect r, Paint pen, Dice d) {
    final n = 3 + d.next(2);
    final w = r.width / n;
    final up = d.chance(.5);
    for (var i = 0; i < n; i++) {
      final box = Rect.fromLTWH(
        r.left + i * w,
        r.top + (up ? r.height * .5 * i / n : r.height * .3),
        w * .62,
        r.height * .36,
      );
      canvas
        ..drawRect(box, pen)
        ..drawLine(
          box.centerLeft + Offset(box.width * .3, 3),
          box.centerLeft + Offset(box.width * .7, -3),
          pen,
        );
      if (i < n - 1) {
        canvas.drawLine(
          box.centerRight,
          box.centerRight + Offset(w * .36, up ? r.height * .5 / n : 0),
          pen,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ScribblePainter old) => old.seed != seed || old.foot != foot;
}
