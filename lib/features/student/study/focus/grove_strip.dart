import '../../../../core/core.dart';
import 'focus_page.dart';
import 'grove_field.dart';
import 'grove_page.dart';

/// The latest trees, seen through a low window on the Study tab.
class GroveStrip extends StatelessWidget {
  const GroveStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final grove = context.watch<GroveStore>();
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final last = grove.trees.length > 6 ? grove.trees.sublist(grove.trees.length - 6) : grove.trees;
    final time = Ambient.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead('Focus grove', top: 34, action: 'All trees', onAction: () => context.push(const GrovePage())),
      Press(
        onTap: () => context.push(const GrovePage()),
        give: .98,
        label: 'Your grove, ${Fmt.plural(grove.trees.length, 'tree')}',
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Corners.soft(22)),
          child: SizedBox(
            height: 158,
            child: LayoutBuilder(builder: (context, box) {
              const ground = 118.0;
              final field = Size(box.maxWidth - 46, 158);
              return Stack(fit: StackFit.expand, children: [
                Sky(hour: hour, dim: context.hues.dark ? .22 : 0, clouds: 3, sun: false),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: GroveField(
                      trees: last,
                      spots: plantOut(last, field, ground: ground, scale: .92),
                      tone: tone,
                      time: time,
                      colorOf: (c) => Hues.toneSolid(context.campus.timetable.course(c).tone),
                      ground: ground,
                      hole: Offset(box.maxWidth - 38, 141),
                    ),
                  ),
                ),
              ]);
            }),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: Text(
            grove.trees.isEmpty ? 'Work without the phone and a tree grows' : '${grove.streak < 2 ? '' : '${grove.streak} days in a row, '}${Fmt.span(Duration(minutes: grove.minutesTotal))} in all',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ),
        const SizedBox(width: 12),
        CampusButton('Plant one', icon: Icons.park_rounded, tone: Tone.quiet, small: true, wide: false, onTap: () => context.push(const FocusPage())),
      ]),
    ]);
  }
}
