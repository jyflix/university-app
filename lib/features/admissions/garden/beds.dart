import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/applicants/plant_look.dart';

/// Seats as flower beds. Every seat is a hole in the soil, every enrolment a
/// flower in it, and an offer that is out keeps its place with a bud.
class SeatBeds extends StatelessWidget {
  const SeatBeds({super.key, required this.onOpen});
  final ValueChanged<Programme> onOpen;

  /// Every bed is [_deep] seats deep, so the wider one has more seats. The gap
  /// between two beds and the rim around each are in pixels.
  static const _deep = 4, _gap = 16.0, _rim = 6.0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final store = context.watch<AdmissionStore>();
    return LayoutBuilder(
      builder: (context, box) {
        final widest = AdmissionStore.programmes
            .map((p) => (p.seats / _deep).ceil())
            .reduce(math.max);
        final pitch = (box.maxWidth - _rim * 2) / widest;
        return Wrap(
          spacing: _gap,
          runSpacing: 18,
          children: [
            for (final p in AdmissionStore.programmes)
              Builder(
                builder: (context) {
                  final filled = store.filled(p.id), left = store.left(p.id);
                  final held = math.min(
                    store.at(Stage.offered).where((a) => a.programmeId == p.id).length,
                    left,
                  );
                  final size = Size(
                    (p.seats / _deep).ceil() * pitch + _rim * 2,
                    _deep * pitch + _rim * 2,
                  );
                  return Press(
                    onTap: () => onOpen(p),
                    label:
                        '${p.name}: $filled of ${p.seats} seats filled, ${Fmt.plural(held, 'offer')} out',
                    hint: 'Shows the files',
                    child: SizedBox(
                      width: size.width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Wrap(
                              spacing: 7,
                              children: [
                                Text(p.short, style: T.label.tint(h.ink)),
                                Text(
                                  left == 0 ? 'full' : '$left left',
                                  style: T.label.weight(480).tint(h.inkSoft),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: filled.toDouble()),
                            duration: context.motion(const Duration(milliseconds: 900)),
                            curve: Moves.ease,
                            builder: (context, grown, _) => CustomPaint(
                              size: size,
                              painter: _BedPainter(
                                Species.of(p.id),
                                p.seats,
                                grown,
                                held,
                                pitch,
                                h.dark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _BedPainter extends CustomPainter {
  _BedPainter(this.species, this.seats, this.filled, this.held, this.pitch, this.dark);
  final Species species;
  final int seats;

  /// Seats taken. Between two whole numbers the last flower is still opening.
  final double filled;
  final int held;
  final double pitch;
  final bool dark;

  Color _on(Color c) => dark ? Color.lerp(c, const Color(0xFF17122E), .16)! : c;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final frame = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7));
    canvas
      ..drawRRect(frame, fill..color = _on(const Color(0xFFD39A63)))
      ..drawRRect(frame.deflate(3), fill..color = _on(const Color(0xFF6B4634)));
    final hole = Paint()..color = _on(const Color(0xFF54352A));
    final leaf = Paint()..color = _on(const Color(0xFF6FB45C));
    final petal = Paint()..color = _on(species.color);
    final pale = Paint()..color = _on(Color.lerp(species.color, const Color(0xFFFFF4E2), .28)!);
    final heart = Paint()..color = _on(species.flower.coreColor);
    final d = Dice(seats * 7 + 1);
    final r = pitch * .52;
    for (var i = 0; i < seats; i++) {
      final c =
          Offset(
            SeatBeds._rim + (i ~/ SeatBeds._deep + .5) * pitch,
            SeatBeds._rim + (i % SeatBeds._deep + .5) * pitch,
          ) +
          Offset(d.unit() - .5, d.unit() - .5) * pitch * .16;
      final turn = d.unit() * 6.28, light = d.chance(.3);
      final open = (filled - i).clamp(0.0, 1.0);
      if (open <= 0) {
        canvas.drawCircle(c, r * .42, hole);
        if (i < filled + held) {
          canvas
            ..drawOval(Rect.fromCenter(center: c, width: r * 1.5, height: r * .8), leaf)
            ..drawCircle(c, r * .46, petal);
        }
        continue;
      }
      for (var k = 0; k < 5; k++) {
        final a = turn + k * math.pi * 2 / 5;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * r * .5 * open,
          r * .47 * open,
          light ? pale : petal,
        );
      }
      canvas.drawCircle(c, r * .27 * open, heart);
    }
  }

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.filled != filled || old.held != held || old.pitch != pitch || old.dark != dark;
}
