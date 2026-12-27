import 'dart:math' as math;

import '../../../core/core.dart';
import 'pocket.dart';

/// The buff file of one applicant, open on the desk. The cover turns aside
/// when it is first shown.
class ApplicantFolder extends StatelessWidget {
  const ApplicantFolder(this.a, {super.key, required this.onSet});
  final Applicant a;
  final void Function(String paper, bool received) onSet;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final buff = Paper.buff.of(context);
    final inside = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Portrait(a),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Entrance score', style: T.tiny.tint(Hues.slipInkSoft)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          a.score == 0 ? 'None yet' : '${a.score}',
                          style: T.figureLarge.size(a.score == 0 ? 24 : 42).tint(Hues.slipInk),
                        ),
                        if (a.score > 0) Text(' of 100', style: T.small.tint(Hues.slipInkSoft)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SlipField('From', a.city),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: SlipField('Found us through', a.source)),
                  const SizedBox(width: 16),
                  Expanded(child: SlipField('First asked', Fmt.day(a.since, now))),
                ],
              ),
              const SizedBox(height: 10),
              SlipField('Phone', a.phone.isEmpty ? 'Not given' : a.phone),
            ],
          ),
        ),
        PaperPocket(a, onSet: onSet),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomPaint(
          painter: _TabPainter(buff),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 34, 5),
            child: Text(
              context.campus.admissions.programme(a.programmeId).short,
              style: T.printed.size(14).tint(Hues.slipInk),
            ),
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: buff,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(5),
                  bottomLeft: Radius.circular(5),
                  bottomRight: Radius.circular(5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1C1030).withValues(alpha: .16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: DefaultTextStyle.merge(style: T.body.tint(Hues.slipInk), child: inside),
            ),
            Positioned.fill(child: _Cover(buff)),
          ],
        ),
      ],
    );
  }
}

/// The cover, swinging open around its left edge and out of sight.
class _Cover extends StatelessWidget {
  const _Cover(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: context.calm ? 1 : 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 1000)),
    curve: const Interval(.3, 1, curve: Curves.easeInOutCubic),
    builder: (context, t, child) => t >= 1
        ? const SizedBox.shrink()
        : IgnorePointer(
            child: Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..rotateY(t * math.pi * .56),
              child: child,
            ),
          ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(color, const Color(0xFF9A6A2C), .08),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Align(
        alignment: const Alignment(0, -.55),
        child: Text(University.name, style: T.heading.tint(Hues.slipInk)),
      ),
    ),
  );
}

class _TabPainter extends CustomPainter {
  _TabPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height + 1;
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(0, 6)
        ..quadraticBezierTo(0, 0, 6, 0)
        ..lineTo(w - 22, 0)
        ..cubicTo(w - 12, 0, w - 12, h, w, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.color != color;
}

/// The photograph, held by a paper clip and never quite straight.
class _Portrait extends StatelessWidget {
  const _Portrait(this.a);
  final Applicant a;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.045,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 5),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1C1030).withValues(alpha: .22),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: FaceAvatar(a.face, size: 104, seed: stableHash(a.id), radius: 1),
        ),
        const Positioned(
          left: 18,
          top: -11,
          child: CustomPaint(size: Size(15, 36), painter: _ClipPainter()),
        ),
      ],
    ),
  );
}

class _ClipPainter extends CustomPainter {
  const _ClipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7B8794);
    canvas.drawPath(
      Path()
        ..moveTo(3, 12)
        ..lineTo(3, 28)
        ..arcToPoint(const Offset(12, 28), radius: const Radius.circular(4.5), clockwise: false)
        ..lineTo(12, 6)
        ..arcToPoint(const Offset(0, 6), radius: const Radius.circular(6), clockwise: false)
        ..lineTo(0, 24),
      wire,
    );
  }

  @override
  bool shouldRepaint(_ClipPainter old) => false;
}
