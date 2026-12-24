import 'dart:math' as math;

import '../../../../core/core.dart';

/// Rings someone, as far as a demo can.
Future<void> showCall(BuildContext context, Person who) => showCampusSheet<void>(
      context,
      title: 'Calling ${who.first}',
      lead: 'Simulated: this demo cannot place calls. A real one would ring ${who.phone}.',
      builder: (context) => Column(children: [
        SizedBox(
          height: 170,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: CustomPaint(painter: _RingsPainter(context.hues.bloom, Ambient.of(context)))),
            FaceAvatar.of(who, size: 92),
          ]),
        ),
        const SizedBox(height: 14),
        CampusButton('Hang up', tone: Tone.bad, icon: Icons.call_end_rounded, onTap: () => Navigator.pop(context)),
      ]),
    );

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.color, this.time) : super(repaint: time);
  final Color color;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (var i = 0; i < 3; i++) {
      final t = (time.value * .5 + i / 3) % 1;
      canvas.drawCircle(size.center(Offset.zero), 46 + t * (math.min(size.width, size.height) / 2 - 48), p..color = color.withValues(alpha: (1 - t) * .6));
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color;
}
