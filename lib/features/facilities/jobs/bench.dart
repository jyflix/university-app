import 'dart:math' as math;

import '../../../core/core.dart';
import '../plan/plan_ink.dart';
import '../plan/plan_painter.dart';
import 'bolt.dart';

/// The picture at the top of a job page: a photograph of the broken thing,
/// taped to a blueprint, with the fault circled. Once you have begun, the bolt
/// to tighten lies beside it.
class Bench extends StatefulWidget {
  const Bench({
    super.key,
    required this.job,
    required this.clear,
    required this.mine,
    required this.onTight,
  });
  final Job job;
  final double clear;

  /// Whether the job is assigned to whoever looks at it. Only they get the
  /// bolt.
  final bool mine;
  final VoidCallback onTight;

  @override
  State<Bench> createState() => BenchState();
}

/// Public, so that the button on the page can [tighten] the bolt as well.
class BenchState extends State<Bench> with SingleTickerProviderStateMixin {
  final _bolt = GlobalKey<BoltState>();

  /// Goes from 0 to 1 when the job is done and the thing works again.
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: widget.job.open ? 0 : 1,
  );

  @override
  void didUpdateWidget(Bench oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.job.open) {
      _run.value = 0;
    } else if (_run.value == 0) {
      context.calm ? _run.value = 1 : _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void tighten() => _bolt.currentState?.tighten();

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final ink = PlanInk.of(context), light = IndoorLight.of(context);
    final fault = Fault.about(job);
    final bolt = widget.mine && (job.status == JobStatus.started || !job.open);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final area = Rect.fromLTRB(20, widget.clear + 12, size.width - 12, size.height - 46);
        final tall = math.min(area.height, 214.0);
        // The photograph is as wide as the thing in it.
        final wide = math.min(
          math.max(tall * .84, tall * .72 * job.kind.wide / 100 + 26),
          size.width * (bolt ? .47 : .62),
        );
        final photo = Rect.fromLTWH(
          bolt ? area.left : (size.width - wide) / 2 - 34,
          area.top + (area.height - tall) / 2,
          wide,
          tall,
        );
        final left = photo.right + 4;
        final span = math.min(size.width - left - 4, area.height + 40);
        final spot = Rect.fromCenter(
          center: Offset((left + size.width - 4) / 2, area.center.dy + 4),
          width: span,
          height: span,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: _DeskPainter(ink))),
            if (bolt)
              Positioned.fromRect(
                rect: spot,
                child: Appear(
                  scale: .5,
                  from: const Offset(60, 0),
                  child: Bolt(key: _bolt, tight: !job.open, onTight: widget.onTight),
                ),
              ),
            AnimatedPositioned.fromRect(
              duration: context.motion(Moves.settle),
              curve: Moves.spring,
              rect: photo.inflate(24),
              child: IgnorePointer(
                child: Semantics(
                  image: true,
                  label: '${job.kind.thing}. ${job.open ? fault.short : 'It works'}',
                  child: AnimatedBuilder(
                    animation: _run,
                    builder: (context, _) => LivePaint(
                      of: (job.id, job.open, light, ink, bolt, _run.value),
                      (canvas, size, time) =>
                          _photo(canvas, size, job, job.open ? fault : null, light, time),
                    ),
                  ),
                ),
              ),
            ),
            if (job.open && !bolt)
              Positioned(
                left: photo.right - 6,
                top: photo.top + photo.height * .18,
                right: 8,
                child: _Remark(fault.short, ink),
              ),
          ],
        );
      },
    );
  }

  void _photo(Canvas canvas, Size size, Job job, Fault? fault, IndoorLight light, double time) {
    final r = Rect.fromLTRB(24, 24, size.width - 24, size.height - 24);
    final p = Paint();
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.035)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRect(
        r.shift(const Offset(3, 6)).inflate(1),
        p..color = const Color(0xFF07182F).withValues(alpha: .4),
      )
      ..drawRect(r, p..color = light.on(const Color(0xFFFFFDF6)));
    final inner = Rect.fromLTRB(r.left + 8, r.top + 8, r.right - 8, r.bottom - 20);
    canvas
      ..save()
      ..clipRect(inner)
      ..drawRect(
        inner,
        p
          ..color = light.wall(
            job.kind.outdoors ? const Color(0xFFBFE3F2) : const Color(0xFFFBDDB6),
          ),
      )
      ..drawRect(
        Rect.fromLTRB(inner.left, inner.bottom - inner.height * .13, inner.right, inner.bottom),
        p
          ..color = light.wall(switch (job.kind) {
            JobKind.bus => const Color(0xFF8D8798),
            JobKind.grounds => const Color(0xFF7DB35E),
            _ => const Color(0xFFC96F55),
          }),
      );
    if (!job.kind.outdoors) {
      canvas.drawRect(
        Rect.fromLTRB(
          inner.left,
          inner.bottom - inner.height * .13 - 3,
          inner.right,
          inner.bottom - inner.height * .13,
        ),
        p..color = light.wall(const Color(0xFFFFF4E2)),
      );
    }
    final u = math.min(inner.height * .9 / 100, inner.width * .9 / job.kind.wide);
    final at = Offset(
      inner.center.dx - job.kind.wide * u / 2,
      inner.bottom - 100 * u - inner.height * .035,
    );
    canvas
      ..translate(at.dx, at.dy)
      ..scale(u);
    paintThing(canvas, job.kind, light, time, fault: fault, was: Fault.about(job), run: _run.value);
    canvas.restore();
    if (fault != null) {
      // Circled by hand.
      final c = at + fault.at * u;
      canvas.drawArc(
        Rect.fromCenter(center: c, width: 42, height: 36),
        .4,
        math.pi * 2.06,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFD8301F),
      );
    }
    // Two strips of tape.
    p.color = const Color(0xFFFFE9A8).withValues(alpha: .82);
    for (final (x, turn) in [(r.left + 8, -.6), (r.right - 8, .55)]) {
      canvas
        ..save()
        ..translate(x, r.top + 2)
        ..rotate(turn)
        ..drawRect(Rect.fromCenter(center: Offset.zero, width: 42, height: 15), p)
        ..restore();
    }
    canvas.restore();
  }
}

/// What is wrong, lettered onto the drawing with a line to the photograph.
class _Remark extends StatelessWidget {
  const _Remark(this.text, this.ink);
  final String text;
  final PlanInk ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 2,
            margin: const EdgeInsets.only(top: 10, right: 7),
            color: ink.mark,
          ),
          Expanded(child: Text(text, style: T.lead.size(17).tint(ink.mark))),
        ],
      ),
    ),
  );
}

class _DeskPainter extends CustomPainter {
  _DeskPainter(this.ink);
  final PlanInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.4),
          radius: 1.3,
          colors: [ink.paper, ink.paper, ink.shade],
          stops: const [0, .35, 1],
        ).createShader(Offset.zero & size),
    );
    final line = Paint()..strokeWidth = 1;
    for (var i = 1; i * 22 < size.longestSide; i++) {
      line.color = ink.soft.withValues(alpha: i % 5 == 0 ? .2 : .09);
      canvas
        ..drawLine(Offset(i * 22, 0), Offset(i * 22, size.height), line)
        ..drawLine(Offset(0, i * 22), Offset(size.width, i * 22), line);
    }
    paintCoffeeRing(canvas, Offset(size.width * .95, size.height * .3), 34, ink);
  }

  @override
  bool shouldRepaint(_DeskPainter old) => old.ink != ink;
}
