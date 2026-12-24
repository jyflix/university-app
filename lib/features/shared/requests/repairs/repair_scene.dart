import 'dart:math' as math;

import '../../../../core/core.dart';
import '../common/ambient_paint.dart';
import '../common/scene_page.dart' show RoomLight;
import '../common/skin.dart';
import 'faults.dart';
import 'things.dart';

/// The broken thing up close, in the state it is in. Whoever is repairing it
/// stands beside it with a spanner. Once repaired, a touch tries it out.
class RepairScene extends StatefulWidget {
  const RepairScene({super.key, required this.clear, required this.job, required this.fixer});

  /// Where the headline ends.
  final double clear;
  final Job job;
  final Person? fixer;

  @override
  State<RepairScene> createState() => RepairSceneState();
}

class RepairSceneState extends State<RepairScene> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), reverseDuration: const Duration(milliseconds: 700));

  bool get _works => !widget.job.open;

  /// Runs the thing for a moment, if it is repaired.
  Future<void> tryIt() async {
    if (!_works) return;
    Buzz.tap(context);
    if (context.calm) {
      _run.value = 1;
      return;
    }
    await _run.forward().orCancel.catchError((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (mounted) await _run.reverse().orCancel.catchError((_) {});
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final light = RoomLight.of(context);
    final clear = widget.clear + 10;
    final fault = job.open ? Fault.about(job) : null;
    final at = job.status == JobStatus.started ? widget.fixer : null;
    return Semantics(
      button: _works,
      label: _works ? 'The repaired ${job.kind.thing.toLowerCase()}. ${job.kind.tryIt}' : 'A picture of what is broken: ${job.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _works ? tryIt : null,
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _RoomPainter(light, clear, wet: job.kind == JobKind.water)),
          TweenAnimationBuilder<double>(
            tween: Tween(end: at == null ? 0 : 1),
            duration: context.motion(const Duration(milliseconds: 700)),
            curve: Moves.spring,
            builder: (context, here, _) => AnimatedBuilder(
              animation: _run,
              builder: (context, _) => LivePaint(
                of: (job.kind, fault, light, here, _run.value, at),
                (canvas, size, time) {
                  final floor = size.height - 22;
                  final u = math.min((floor - clear) / 100, size.width * .72 / job.kind.wide);
                  // Makes room for whoever repairs it.
                  final x = size.width * (.52 + .12 * here) - job.kind.wide * u / 2;
                  canvas
                    ..save()
                    ..translate(x, floor - 100 * u + (job.kind == JobKind.network ? 12 * u : 0))
                    ..scale(u);
                  paintThing(canvas, job.kind, light, time, fault: fault, run: _run.value);
                  canvas.restore();
                  if (here > 0 && at != null) _paintFixer(canvas, size, at.face, here, u, time);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _paintFixer(Canvas canvas, Size size, Face face, double here, double u, double time) {
    final s = u * .98;
    final work = math.sin(time * 5) * (math.sin(time * .7) > -.3 ? 1 : .15);
    canvas
      ..save()
      ..translate(size.width * .02 - 90 * u * (1 - here), size.height - 100 * s + 6)
      ..scale(s)
      ..translate(50, 100)
      ..rotate(work * .015)
      ..translate(-50, -100);
    paintFace(canvas, face);
    // Arm, hand and spanner in front.
    final skin = skinOf(face);
    final arm = Paint()
      ..color = skin
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas
      ..translate(86, 96)
      ..rotate(-.5 + work * .16)
      ..drawLine(Offset.zero, const Offset(18, -15), arm)
      ..drawLine(const Offset(-2, 1.4), const Offset(3, -2.6), arm
        ..color = const Color(0xFF1F6E78)
        ..strokeWidth = 16)
      ..translate(20, -17)
      ..rotate(.5);
    final head = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(0, -34), radius: 8.4)), Path()..addRect(const Rect.fromLTRB(-3.2, -46, 3.2, -34)));
    final steel = Paint()..color = const Color(0xFFA9B6C6);
    canvas
      ..drawPath(head, steel)
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-2.8, -30, 2.8, 9), const Radius.circular(2.8)), steel)
      ..drawCircle(Offset.zero, 6.4, Paint()..color = skin)
      ..restore();
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.light, this.clear, {required this.wet});
  final RoomLight light;
  final double clear;
  final bool wet;

  @override
  void paint(Canvas canvas, Size size) {
    final floor = size.height - 46;
    final dado = clear + (floor - clear) * .5;
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFFCE8C9)))
      ..drawRect(Rect.fromLTRB(0, wet ? clear + 4 : dado, size.width, floor), p..color = light.wall(wet ? const Color(0xFFCFE8DF) : const Color(0xFFF4C39B)));
    if (wet) {
      final grout = Paint()
        ..color = light.wall(const Color(0xFFB2D3C9))
        ..strokeWidth = 1.4;
      final step = size.width / 11;
      for (var y = clear + 4 + step; y < floor; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grout);
      }
      for (var i = 1; i < 11; i++) {
        canvas.drawLine(Offset(step * i, clear + 4), Offset(step * i, floor), grout);
      }
      canvas.drawRect(Rect.fromLTRB(0, clear, size.width, clear + 5), p..color = light.wall(const Color(0xFF7DB8AA)));
    } else {
      canvas.drawRect(Rect.fromLTRB(0, dado - 3, size.width, dado + 1), p..color = light.wall(const Color(0xFFD98E62)));
    }
    canvas
      ..drawRect(Rect.fromLTRB(0, floor, size.width, size.height), p..color = light.wall(const Color(0xFFC96F55)))
      ..drawRect(Rect.fromLTRB(0, floor - 7, size.width, floor), p..color = light.wall(const Color(0xFFFFF4E2)))
      ..drawRect(Rect.fromLTRB(0, floor, size.width, floor + 3), p..color = light.wall(const Color(0xFFA95642)));
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.light != light || old.clear != clear || old.wet != wet;
}
