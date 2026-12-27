import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/hues.dart';
import '../design/type.dart';
import '../motion/appear.dart';
import '../motion/press.dart';
import 'slip.dart';

/// One pad of blank slips in a [PadTray]. A tap opens the form to fill in.
class Pad {
  const Pad(this.label, {required this.icon, required this.paper, required this.onTap});

  /// What you would ask for: `Outpass`, `A repair`.
  final String label;
  final IconData icon;
  final Paper paper;

  /// Usually `(sheet) => sheet.pushPaper(FormPage(), paper: Paper.canary)`,
  /// so the page grows out of the top sheet.
  final void Function(BuildContext sheet) onTap;
}

/// A tray of pads that scrolls sideways. The top sheet lifts under the finger.
class PadTray extends StatelessWidget {
  const PadTray(this.pads, {super.key});
  final List<Pad> pads;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          for (final (i, p) in pads.indexed)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 14),
              child: Appear(
                index: i,
                from: const Offset(26, 0),
                child: _PadStack(p, seed: i),
              ),
            ),
        ],
      ),
    ),
  );
}

class _PadStack extends StatelessWidget {
  const _PadStack(this.pad, {required this.seed});
  final Pad pad;
  final int seed;

  static const _w = 126.0, _h = 118.0;

  @override
  Widget build(BuildContext context) {
    return Press.builder(
      onTap: () => pad.onTap(context),
      give: 1,
      label: pad.label,
      builder: (context, t) => ExcludeSemantics(
        child: SizedBox(
          width: _w,
          height: _h + 7,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _SheetsPainter(pad.paper.of(context), seed)),
              ),
              Positioned(
                left: 0,
                top: 0,
                width: _w,
                height: _h,
                child: Transform(
                  // The free edge at the bottom comes up towards you.
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0022)
                    ..rotateX(.42 * t),
                  child: Slip(
                    paper: pad.paper,
                    lift: .5 + t,
                    padding: const EdgeInsets.fromLTRB(12, 22, 10, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(pad.icon, size: 27, color: Hues.slipInk),
                        const Spacer(),
                        Text(
                          pad.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.weight(660).tint(Hues.slipInk),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(left: 0, right: 0, top: 0, child: Binding(pad.paper)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The glued strip across the top of a pad.
class Binding extends StatelessWidget {
  const Binding(this.paper, {super.key, this.height = 11});
  final Paper paper;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: Color.lerp(paper.of(context), const Color(0xFF2A1A3E), .62),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
    ),
  );
}

/// The sheets still under the top one.
class _SheetsPainter extends CustomPainter {
  _SheetsPainter(this.color, this.seed);
  final Color color;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Rect.fromLTWH(0, 0, size.width, size.height - 7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(base.translate(0, 9), const Radius.circular(5)),
      Paint()
        ..color = const Color(0xFF1C1030).withValues(alpha: .13)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    for (var i = 3; i > 0; i--) {
      canvas
        ..save()
        ..translate(size.width / 2, 0)
        ..rotate(math.sin(seed * 2.3 + i * 1.9) * .011)
        ..translate(-size.width / 2, 0)
        ..drawRRect(
          RRect.fromRectAndRadius(base.translate(0, i * 2.2), const Radius.circular(5)),
          Paint()..color = Color.lerp(color, const Color(0xFF2A1A3E), .05 + i * .045)!,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_SheetsPainter old) => old.color != color;
}
