import 'dart:math' as math;

import '../../../../core/core.dart';
import '../common/ambient_paint.dart';
import '../common/callouts.dart';
import '../common/scene_page.dart' show RoomLight;
import 'faults.dart';
import 'things.dart';

/// The six things to choose from, each drawn on its own piece of wall.
class ThingGrid extends StatelessWidget {
  const ThingGrid({super.key, required this.onPick});
  final ValueChanged<JobKind> onPick;

  @override
  Widget build(BuildContext context) {
    final light = RoomLight.of(context);
    Widget tile(JobKind kind) => Expanded(
          child: Press(
            onTap: () {
              Buzz.tap(context);
              onPick(kind);
            },
            tilt: true,
            label: kind.thing,
            child: Column(children: [
              AspectRatio(aspectRatio: 1.06, child: _Wall(light, child: LivePaint(of: (kind, light), (canvas, size, time) => _fit(canvas, size, kind, light, time)))),
              const SizedBox(height: 7),
              Text(kind == JobKind.other ? 'Door, other' : kind.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label.tint(context.hues.ink)),
            ]),
          ),
        );
    const k = JobKind.values;
    return Column(children: [
      for (var r = 0; r < 2; r++)
        Padding(
          padding: EdgeInsets.only(top: r == 0 ? 0 : 14),
          child: Row(children: [tile(k[r * 3]), const SizedBox(width: 12), tile(k[r * 3 + 1]), const SizedBox(width: 12), tile(k[r * 3 + 2])]),
        ),
    ]);
  }
}

/// Draws [kind] as large as [size] allows, standing on the floor of [_Wall].
void _fit(Canvas canvas, Size size, JobKind kind, RoomLight light, double time, {Fault? fault}) {
  final r = _box(size, kind);
  canvas
    ..save()
    ..translate(r.left, r.top)
    ..scale(r.height / 100);
  paintThing(canvas, kind, light, time, fault: fault);
  canvas.restore();
}

Rect _box(Size size, JobKind kind) {
  final u = math.min(size.height * .84 / 100, size.width * (size.width > 200 ? .56 : .84) / kind.wide);
  // Names need room beside a large picture. Things on a shelf hang higher than things on the floor.
  final base = size.height * .92 + (kind == JobKind.network ? 14 * u : 0);
  return Rect.fromLTWH((size.width - kind.wide * u) / 2, base - 100 * u, kind.wide * u, 100 * u);
}

class _Wall extends StatelessWidget {
  const _Wall(this.light, {required this.child});
  final RoomLight light;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: ShapeBorderClipper(shape: Corners.soft()),
        child: CustomPaint(painter: _PatchPainter(light), child: child),
      );
}

class _PatchPainter extends CustomPainter {
  _PatchPainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFFBDDB6)))
      ..drawRect(Rect.fromLTRB(0, size.height * .84, size.width, size.height), p..color = light.wall(const Color(0xFFC96F55)))
      ..drawRect(Rect.fromLTRB(0, size.height * .84 - 3, size.width, size.height * .84), p..color = light.wall(const Color(0xFFFFF4E2)));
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

  @override
  Widget build(BuildContext context) {
    final light = RoomLight.of(context);
    return SizedBox(
      height: 252,
      child: _Wall(
        light,
        child: Callouts<Fault>(
          picked: fault,
          onPick: onPick,
          spots: (size) {
            final r = _box(size, kind);
            return [for (final f in Fault.of(kind)) (value: f, label: f.short, at: r.topLeft + f.at * (r.height / 100))];
          },
          picture: LivePaint(of: (kind, light, fault), (canvas, size, time) => _fit(canvas, size, kind, light, time, fault: fault)),
        ),
      ),
    );
  }
}
