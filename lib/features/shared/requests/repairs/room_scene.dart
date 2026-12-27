import 'dart:math' as math;

import '../../../../core/core.dart';

/// An ordinary room with six things in it. What you reported is broken in the
/// picture too, with its job card tied to it. Touch anything else to report it.
class RepairRoom extends StatelessWidget {
  const RepairRoom({super.key, required this.clear, required this.jobs, required this.onThing});

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// The job to show on each thing. A thing without one works.
  final Map<JobKind, Job> jobs;
  final void Function(BuildContext thing, JobKind kind) onThing;

  /// The six things in the order they are painted, from back to front.
  static const _kinds = [
    JobKind.other,
    JobKind.water,
    JobKind.power,
    JobKind.network,
    JobKind.cleaning,
    JobKind.furniture,
  ];

  /// Where each thing stands. The unit follows the space between the headline
  /// and the floor, the gaps follow the width.
  static Rect _place(JobKind kind, Size size, double clear) {
    final floor = size.height - 26;
    final u = math.min((floor - clear - 12) / 101, size.width / 258);
    final (left, base, scale) = switch (kind) {
      JobKind.water => (-9 * u, floor, 1.0),
      JobKind.power => (size.width * .5 - 74 * u, floor - 3, 1.0),
      JobKind.network => (size.width * .5 + 34 * u, floor - 26 * u, .8),
      JobKind.furniture => (size.width * .5 - 34 * u, floor + 11, .7),
      JobKind.cleaning => (size.width - 110 * u, floor, .8),
      _ => (size.width - 58 * u, floor - 2, 1.02),
    };
    final k = u * scale;
    return Rect.fromLTWH(left, base - 100 * k, kind.wide * k, 100 * k);
  }

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final faults = {
      for (final e in jobs.entries)
        if (e.value.open) e.key: Fault.about(e.value),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _WallPainter(light, _place(JobKind.water, size, clear))),
            ),
            Positioned.fill(
              child: LivePaint(
                of: Object.hash(light, clear, Object.hashAll(faults.entries.map((e) => e.value))),
                (canvas, size, time) {
                  for (final kind in _kinds) {
                    final r = _place(kind, size, clear);
                    canvas
                      ..save()
                      ..translate(r.left, r.top)
                      ..scale(r.height / 100);
                    paintThing(canvas, kind, light, time, fault: faults[kind]);
                    canvas.restore();
                  }
                },
              ),
            ),
            for (final kind in _kinds)
              Positioned.fromRect(
                rect: _reach(_place(kind, size, clear), kind),
                child: Builder(
                  builder: (context) => Semantics(
                    button: true,
                    label: jobs[kind] == null
                        ? '${kind.thing}, works. Report it'
                        : '${kind.thing}. ${jobs[kind]!.title}. ${jobLine(jobs[kind]!, context.campus.people)}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Buzz.tap(context);
                        onThing(context, kind);
                      },
                    ),
                  ),
                ),
              ),
            for (final e in jobs.entries)
              _tag(context, e.key, e.value, _place(e.key, size, clear), size),
          ],
        );
      },
    );
  }

  /// The part of [r] that can be touched. The router hangs above the broom, so
  /// both get less, or one would cover the other.
  Rect _reach(Rect r, JobKind kind) => switch (kind) {
    JobKind.network => Rect.fromLTRB(r.left, r.top, r.right, r.top + r.height * .5),
    JobKind.cleaning => Rect.fromLTRB(r.left, r.top + r.height * .32, r.right, r.bottom),
    _ => r,
  };

  Widget _tag(BuildContext context, JobKind kind, Job job, Rect r, Size size) {
    final at = Fault.about(job).at;
    final x = (r.left + at.dx * r.height / 100).clamp(46.0, size.width - 58);
    final string = r.height * (kind == JobKind.power ? .28 : .1);
    // A tag on something near the floor stays in the picture.
    final y = math.min(r.top + at.dy * r.height / 100 + 4, size.height - string - 36);
    return Positioned(
      left: x - 50,
      top: y,
      width: 100,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: JobTag(job, string: string, seed: kind.index),
        ),
      ),
    );
  }
}

/// A buff luggage label on a string, saying who has the job.
class JobTag extends StatelessWidget {
  const JobTag(this.job, {super.key, required this.string, this.seed = 0});
  final Job job;

  /// Length of the string it hangs on.
  final double string;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final fixer = context.campus.people.find(job.assigneeId)?.first;
    final text = switch (job.status) {
      JobStatus.raised => 'Asked',
      JobStatus.assigned => 'With ${fixer ?? 'facilities'}',
      JobStatus.started => '${fixer ?? 'Someone'} is on it',
      JobStatus.done => 'Try it',
      JobStatus.confirmed => 'Fixed',
    };
    return Sway(
      pivot: Alignment.topCenter,
      turn: (t) => math.sin(t * 1.3 + seed) * .05,
      child: Column(
        children: [
          Container(width: 1.6, height: string, color: const Color(0xFFB9743C)),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: Paper.buff.of(context),
              shadows: const [
                BoxShadow(color: Color(0x40241C30), blurRadius: 5, offset: Offset(0, 2)),
              ],
              shape: const BeveledRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(6),
                  bottom: Radius.circular(1),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 6, 9, 5),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: T.tiny.weight(700).tint(job.urgent ? Hues.stampRed : Hues.slipInk),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Oil paint to shoulder height, whitewash above it, tiles by the basin, a
/// red cement floor.
class _WallPainter extends CustomPainter {
  _WallPainter(this.light, this.basin);
  final IndoorLight light;
  final Rect basin;

  @override
  void paint(Canvas canvas, Size size) {
    final floor = size.height - 58;
    final dado = basin.top + basin.height * .42;
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFFCE8C9)))
      ..drawRect(
        Rect.fromLTRB(0, dado, size.width, floor),
        p..color = light.wall(const Color(0xFFF4C39B)),
      )
      ..drawRect(
        Rect.fromLTRB(0, dado - 3, size.width, dado + 1),
        p..color = light.wall(const Color(0xFFD98E62)),
      );

    // Tiles behind the basin.
    final u = basin.height / 100;
    final right = basin.left + 66 * u;
    canvas.drawRect(
      Rect.fromLTRB(0, basin.top - 7 * u, right, floor),
      p..color = light.wall(const Color(0xFFD9ECE4)),
    );
    final grout = Paint()
      ..color = light.wall(const Color(0xFFB6D6CC))
      ..strokeWidth = 1.2;
    final step = 13 * u;
    for (var y = basin.top + 6 * u; y < floor; y += step) {
      canvas.drawLine(Offset(0, y), Offset(right, y), grout);
    }
    for (var x = right - step; x > 0; x -= step) {
      canvas.drawLine(Offset(x, basin.top - 7 * u), Offset(x, floor), grout);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(0, basin.top - 10 * u, right + 3 * u, basin.top - 7 * u),
        p..color = light.wall(const Color(0xFF7DB8AA)),
      )
      ..drawRect(
        Rect.fromLTRB(right, basin.top - 10 * u, right + 3 * u, floor),
        p..color = light.wall(const Color(0xFF7DB8AA)),
      );

    canvas
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, size.height),
        p..color = light.wall(const Color(0xFFC96F55)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor - 7, size.width, floor),
        p..color = light.wall(const Color(0xFFFFF4E2)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, floor + 3),
        p..color = light.wall(const Color(0xFFA95642)),
      );
    final seam = Paint()
      ..color = light.wall(const Color(0xFFB9624A))
      ..strokeWidth = 1.4;
    for (var i = -1; i < 7; i++) {
      final x = size.width * (i + .5) / 6;
      canvas.drawLine(
        Offset(x, floor + 3),
        Offset(x + (x - size.width / 2) * .5, size.height),
        seam,
      );
    }
  }

  @override
  bool shouldRepaint(_WallPainter old) => old.light != light || old.basin != basin;
}
