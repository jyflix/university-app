import 'dart:ui' as ui;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';

/// The choice between light, dark and whatever the phone does, as a strip of
/// sky. The sun turns into the moon as you drag it across.
class LookSky extends StatefulWidget {
  const LookSky({super.key, required this.value, required this.onChanged});
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  State<LookSky> createState() => _LookSkyState();
}

class _LookSkyState extends State<LookSky> with SingleTickerProviderStateMixin {
  static const _stops = [ThemeMode.light, ThemeMode.system, ThemeMode.dark];
  static const _names = ['Light', 'Like the phone', 'Dark'];
  static const _edge = 46.0;

  late final _at = AnimationController.unbounded(
    vsync: this,
    value: _stops.indexOf(widget.value) / 2,
  );
  bool _held = false;

  @override
  void didUpdateWidget(LookSky old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_held) _settle(_stops.indexOf(widget.value));
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  void _settle(int stop, [double speed = 0]) {
    if (context.calm) {
      _at.value = stop / 2;
    } else {
      _at.animateWith(
        SpringSimulation(
          SpringDescription.withDurationAndBounce(
            duration: const Duration(milliseconds: 460),
            bounce: .24,
          ),
          _at.value,
          stop / 2,
          speed,
          snapToEnd: true,
        ),
      );
    }
  }

  void _pick(int stop, [double speed = 0]) {
    Buzz.tap(context);
    _settle(stop, speed);
    if (_stops[stop] != widget.value) widget.onChanged(_stops[stop]);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final run = box.maxWidth - _edge * 2;
            return ExcludeSemantics(
              child: GestureDetector(
                onTapUp: (d) =>
                    _pick((((d.localPosition.dx - _edge) / run) * 2).round().clamp(0, 2)),
                onHorizontalDragStart: (_) {
                  _at.stop();
                  _held = true;
                },
                onHorizontalDragUpdate: (d) =>
                    _at.value = (_at.value + d.delta.dx / run).clamp(-.03, 1.03),
                onHorizontalDragEnd: (d) {
                  _held = false;
                  final v = (d.primaryVelocity ?? 0) / run;
                  _pick(((_at.value + v * .12) * 2).round().clamp(0, 2), v);
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size(box.maxWidth, 96),
                    painter: _StripPainter(_at, _edge),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            for (final (i, name) in _names.indexed)
              Expanded(
                flex: i == 1 ? 4 : 3,
                child: Press(
                  onTap: () => _pick(i),
                  give: .94,
                  selected: _stops[i] == widget.value,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: [Alignment.centerLeft, Alignment.center, Alignment.centerRight][i],
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: T.label
                          .weight(_stops[i] == widget.value ? 720 : 520)
                          .tint(_stops[i] == widget.value ? h.bloomText : h.inkSoft),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.at, this.edge) : super(repaint: at);
  final Animation<double> at;
  final double edge;

  @override
  void paint(Canvas canvas, Size size) {
    final t = at.value.clamp(0.0, 1.0);
    // From noon through dusk to midnight.
    final tone = SkyTone.at(12 + t * 11);
    final frame = Offset.zero & size;
    canvas
      ..save()
      ..clipRSuperellipse(RSuperellipse.fromRectAndRadius(frame, const Radius.circular(28)))
      ..drawRect(
        frame,
        Paint()
          ..shader = ui.Gradient.linear(
            frame.topCenter,
            frame.bottomCenter,
            [tone.top, tone.middle, tone.low],
            const [0, .6, 1],
          ),
      );
    final d = Dice(31);
    final star = Paint();
    for (var i = 0; i < 34; i++) {
      final o = Offset(d.unit() * size.width, d.unit() * size.height * .66);
      star.color = Colors.white.withValues(
        alpha: ((tone.night - .3) / .7).clamp(0, 1) * (.4 + d.unit() * .6),
      );
      canvas.drawCircle(o, .6 + d.unit() * .9, star);
    }
    final cloud = Color.lerp(
      Colors.white,
      tone.middle,
      .2 + tone.night * .6,
    )!.withValues(alpha: .85 - tone.night * .5);
    paintCloud(canvas, Offset(size.width * .3, 34), 54, cloud);
    paintCloud(canvas, Offset(size.width * .74, 46), 70, cloud);

    final c = Offset(edge + (size.width - edge * 2) * at.value, size.height * .47);
    final body = Color.lerp(
      Color.lerp(const Color(0xFFFFE9A8), const Color(0xFFFFC46B), tone.glow),
      const Color(0xFFF6EFD9),
      (t * 2 - 1).clamp(0, 1),
    )!;
    canvas.drawCircle(
      c,
      56,
      Paint()
        ..shader = ui.Gradient.radial(c, 56, [
          body.withValues(alpha: .5 - t * .2),
          body.withValues(alpha: 0),
        ]),
    );
    // Past dusk, the bite of the moon comes in from the right.
    final bite = Offset(62 - 50 * Curves.easeInOut.transform((t * 2 - 1).clamp(0, 1)), -9);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: 25)),
        Path()..addOval(Rect.fromCircle(center: c + bite, radius: 21.5)),
      ),
      Paint()..color = body,
    );

    canvas
      ..drawPath(
        hillPath(size, size.height * .8, rise: 9, seed: 3),
        Paint()..color = tone.haze(const Color(0xFF4F9271), .35),
      )
      ..drawPath(
        hillPath(size, size.height * .9, rise: 7, seed: 8),
        Paint()..color = tone.on(const Color(0xFF3B7D57)),
      );
    paintGulmohar(
      canvas,
      Offset(size.width * .16, size.height + 3),
      40,
      tone,
      time: Ambient.restingTime,
      seed: 3,
    );
    paintClockTower(canvas, Offset(size.width * .57, size.height), 44, tone, hour: 12 + t * 11);
    paintTree(canvas, Offset(size.width * .87, size.height + 2), 30, tone, seed: 4);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.edge != edge;
}
