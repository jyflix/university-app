import 'dart:math' as math;

import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall_palette.dart';

/// A bar drawn in chalk: an outline that is not quite straight, filled with
/// quick strokes. It grows as votes come in.
class ChalkBar extends StatelessWidget {
  const ChalkBar(
    this.share, {
    super.key,
    this.height = 34,
    this.color = HallPalette.chalk,
    this.seed = 1,
  });
  final double share;
  final double height;
  final Color color;
  final int seed;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: share),
    duration: context.motion(Moves.settle),
    curve: Moves.spring,
    builder: (_, v, _) =>
        CustomPaint(size: Size(double.infinity, height), painter: _BarPainter(v, color, seed)),
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.share, this.color, this.seed);
  final double share;
  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = math.max(5.0, (size.width - 4) * share.clamp(0, 1));
    final d = Dice(seed * 13);
    double wobble() => (d.unit() - .5) * h * .09;
    final box = Path()
      ..moveTo(1 + wobble(), 2)
      ..quadraticBezierTo(w * .5, 1 + wobble() * 1.6, w, 2 + wobble())
      ..quadraticBezierTo(w + wobble(), h * .5, w - 1, h - 2)
      ..quadraticBezierTo(w * .5, h - 2 + wobble() * 1.6, 1, h - 2 + wobble())
      ..close();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..strokeWidth = math.max(1.8, h * .075);
    canvas
      ..save()
      ..clipPath(box)
      ..drawPath(box, Paint()..color = color.withValues(alpha: .2));
    line.strokeWidth = math.max(1.3, h * .085);
    final step = math.max(5.0, h * .26);
    for (var x = -h; x < w + h; x += step) {
      final j = wobble();
      canvas.drawLine(
        Offset(x + j, h + 1),
        Offset(x + h * .62 + j, -1),
        line..color = color.withValues(alpha: .78),
      );
    }
    canvas
      ..restore()
      ..drawPath(box, line..color = color);
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.share != share || old.color != color;
}

/// A ring drawn round something with one turn of the hand.
class ChalkRing extends CustomPainter {
  ChalkRing(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final c = size.center(Offset.zero);
    final a = math.max(size.width, 26) * .5 + 9, b = size.height * .5 + 3;
    final path = Path();
    for (var i = 0; i <= 44 * t; i++) {
      // A little more than one full turn, and wider at the end than at the
      // start.
      final k = i / 44, w = -2.2 + k * 7.1, r = .94 + .13 * k;
      final p = c + Offset(math.cos(w) * a * r, math.sin(w) * b * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(ChalkRing old) => old.t != t || old.color != color;
}

/// Says where the answers to [poll] come from. The app makes them up, except
/// for those of Ira, the student whose role can be played.
String whoAnswers(BuildContext context, Poll poll) {
  final ira = poll.section == context.campus.people.persona(Role.student).section;
  if (!poll.open) return 'This phone made up the answers${ira ? ', all\u00A0but\u00A0Ira’s' : ''}.';
  if (!context.watch<Session>().live) {
    return 'Living campus is off in the settings. ${ira ? 'Only Ira can answer.' : 'Nobody answers.'}';
  }
  return 'This phone makes up the answers${ira ? ', all\u00A0but\u00A0Ira’s' : ''}.';
}

/// A running question on a small board, for lists.
class PollCard extends StatelessWidget {
  const PollCard(this.poll, {super.key});
  final Poll poll;

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    final total = context.campus.people.section(poll.section).length;
    return Container(
      decoration: BoxDecoration(
        color: look.board,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: look.frameLight, width: 5),
      ),
      child: ChalkGrain(
        board: look.board,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChalkText(poll.question, size: 19, weight: 650, lines: 3),
              const SizedBox(height: 3),
              ChalkText(
                '${poll.section}, ${poll.votes.length} of $total answered. ${whoAnswers(context, poll)}',
                size: 14.5,
                lines: 3,
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < poll.options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(flex: 6, child: ChalkText(poll.options[i], size: 15, lines: 2)),
                      const SizedBox(width: 10),
                      Expanded(flex: 5, child: ChalkBar(poll.share(i), height: 15, seed: i + 2)),
                      SizedBox(
                        width: 30,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: RollingNumber(
                            poll.countFor(i),
                            style: T.figureSmall.tint(HallPalette.chalk),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
