import 'dart:math' as math;

import '../../../../core/core.dart';
import '../point_at.dart';

/// The six things to choose from, each drawn on its own piece of wall.
class ThingGrid extends StatelessWidget {
  const ThingGrid({super.key, required this.onPick});
  final ValueChanged<JobKind> onPick;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    Widget tile(JobKind kind) => Expanded(
      child: Press(
        onTap: () {
          Buzz.tap(context);
          onPick(kind);
        },
        tilt: true,
        label: kind.thing,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.06,
              child: _Wall(
                light,
                child: LivePaint(
                  of: (kind, light),
                  (canvas, size, time) => _draw(
                    canvas,
                    _place(size, kind, size.width * .08, size.width * .08),
                    kind,
                    light,
                    time,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              kind == JobKind.other ? 'Door or other' : kind.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.label.tint(context.hues.ink),
            ),
          ],
        ),
      ),
    );
    const k = JobKind.values;
    return Column(
      children: [
        for (var r = 0; r < 2; r++)
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : 14),
            child: Row(
              children: [
                tile(k[r * 3]),
                const SizedBox(width: 12),
                tile(k[r * 3 + 1]),
                const SizedBox(width: 12),
                tile(k[r * 3 + 2]),
              ],
            ),
          ),
      ],
    );
  }
}

void _draw(
  Canvas canvas,
  Placement at,
  JobKind kind,
  IndoorLight light,
  double time, {
  Fault? fault,
}) {
  canvas.save();
  at.apply(canvas);
  paintThing(canvas, kind, light, time, fault: fault);
  canvas.restore();
}

/// Puts the thing on the floor of [_Wall], as large as the room between the
/// names allows. The router hangs on the wall, so less of its height counts.
Placement _place(Size size, JobKind kind, double left, double right) => Placement.fit(
  size,
  kind == JobKind.power
      ? const Rect.fromLTRB(8, 0, 98, 100)
      : Rect.fromLTRB(0, 0, kind.wide, kind == JobKind.network ? 86 : 100),
  left: left,
  right: right,
  foot: size.height * .92,
  tallest: size.height * .84,
);

class _Wall extends StatelessWidget {
  const _Wall(this.light, {required this.child});
  final IndoorLight light;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(shape: Corners.soft()),
    child: CustomPaint(painter: _PatchPainter(light), child: child),
  );
}

class _PatchPainter extends CustomPainter {
  _PatchPainter(this.light);
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFFBDDB6)))
      ..drawRect(
        Rect.fromLTRB(0, size.height * .84, size.width, size.height),
        p..color = light.wall(const Color(0xFFC96F55)),
      )
      ..drawRect(
        Rect.fromLTRB(0, size.height * .84 - 3, size.width, size.height * .84),
        p..color = light.wall(const Color(0xFFFFF4E2)),
      );
  }

  @override
  bool shouldRepaint(_PatchPainter old) => old.light != light;
}

/// One thing up close. Touch the part that is wrong: it breaks in the picture
/// too, so you can see that it was understood.
class PartPicker extends StatelessWidget {
  const PartPicker({super.key, required this.kind, required this.fault, required this.onPick});
  final JobKind kind;
  final Fault? fault;
  final ValueChanged<Fault> onPick;

  /// The parts with their name on the left. The others have it on the right.
  static const _left = {Fault.dry, Fault.drain, Fault.fan, Fault.web, Fault.floor, Fault.hinge};

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    return SizedBox(
      height: math.min(252, MediaQuery.sizeOf(context).height * .33),
      child: _Wall(
        light,
        child: PointAt<Fault>(
          parts: [
            for (final f in Fault.of(kind))
              (value: f, name: f.short, at: f.at, left: _left.contains(f)),
          ],
          picked: fault,
          onPick: onPick,
          place: (size, left, right) => _place(size, kind, left, right),
          picture: (at) => LivePaint(
            of: (kind, light, fault, at),
            (canvas, size, time) => _draw(canvas, at, kind, light, time, fault: fault),
          ),
        ),
      ),
    );
  }
}
