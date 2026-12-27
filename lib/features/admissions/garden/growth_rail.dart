import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../../shared/applicants/plant_look.dart';
import '../../shared/applicants/words.dart';

/// The whole season in one line: how many files stand at each stage. Touch one
/// to walk there.
class GrowthRail extends StatelessWidget {
  const GrowthRail({super.key, required this.counts, required this.here, required this.onGo});
  final Map<Stage, int> counts;

  /// The part of the bench on screen.
  final Stage here;
  final ValueChanged<Stage> onGo;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: 47 + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15).scale(45),
        child: Stack(
          children: [
            Positioned(left: 0, right: 0, top: 47, height: 1.5, child: ColoredBox(color: h.line)),
            Positioned(
              left: 0,
              right: 0,
              top: 46,
              height: 3.5,
              child: AnimatedAlign(
                duration: context.motion(Moves.brisk),
                curve: Moves.ease,
                alignment: Alignment(here.index / 2 - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / Stage.values.length,
                  child: Center(
                    child: Container(
                      width: 46,
                      decoration: BoxDecoration(
                        color: h.bloom,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final s in Stage.values)
                  Expanded(
                    child: Press(
                      onTap: () => onGo(s),
                      give: .92,
                      selected: s == here,
                      label: '${counts[s]} ${s.many.toLowerCase()}. ${s.means}',
                      child: ExcludeSemantics(
                        child: Column(
                          children: [
                            SizedBox(
                              height: 47,
                              width: double.infinity,
                              child: CustomPaint(painter: _SprigPainter(s, h.dark)),
                            ),
                            const SizedBox(height: 7),
                            RollingNumber(counts[s]!, style: T.figure.size(18).tint(h.ink)),
                            const SizedBox(height: 2),
                            Text(
                              s.many,
                              maxLines: 1,
                              style: T.tiny
                                  .weight(s == here ? 680 : 520)
                                  .tint(s == here ? h.ink : h.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A plant at one stage, growing straight out of the line.
class _SprigPainter extends CustomPainter {
  _SprigPainter(this.stage, this.dark);
  final Stage stage;
  final bool dark;

  static const _kinds = ['bio', 'ece', 'eco', 'des', 'cse'];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height);
    const unit = [.95, .8, .56, .43, .36];
    paintPlant(
      canvas,
      PlantLook.seeded(_kinds[stage.index], 40 + stage.index * 3),
      stage.level,
      unit: unit[stage.index],
      light: (c) => dark ? Color.lerp(c, const Color(0xFF17122E), .08)! : c,
    );
  }

  @override
  bool shouldRepaint(_SprigPainter old) => old.stage != stage || old.dark != dark;
}
