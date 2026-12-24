import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import 'focus_page.dart';
import 'grove_field.dart';

/// Every tree ever planted, in a field that scrolls. Tap one to hear what it
/// was for.
class GrovePage extends StatefulWidget {
  const GrovePage({super.key});

  @override
  State<GrovePage> createState() => _GrovePageState();
}

class _GrovePageState extends State<GrovePage> {
  int? _chosen;

  void _tap(Offset at, List<GroveSpot> spots) {
    int? hit;
    // Front trees last, so they win.
    for (final s in spots) {
      if ((at.dx - s.base.dx).abs() < s.height * .36 && at.dy < s.base.dy + 14 && at.dy > s.base.dy - s.height * .95) hit = s.index;
    }
    Buzz.tick(context);
    setState(() => _chosen = hit == _chosen ? null : hit);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final grove = context.watch<GroveStore>();
    final trees = grove.trees;
    final table = context.campus.timetable;
    final hour = now.hour + now.minute / 60;
    final dim = h.dark ? .22 : 0.0;
    final tone = SkyTone.at(hour, dim: dim);
    final pad = MediaQuery.paddingOf(context);
    final time = Ambient.of(context);
    final picked = _chosen == null || _chosen! >= trees.length ? null : trees[_chosen!];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: tone.darkSky),
      child: Scaffold(
        backgroundColor: h.ground,
        body: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final size = Size(box.maxWidth > trees.length * 46.0 ? box.maxWidth : trees.length * 46.0, box.maxHeight);
              final ground = size.height * .62;
              final spots = plantOut(trees, size, ground: ground, scale: (size.height / 560).clamp(.7, 1.25));
              return Stack(fit: StackFit.expand, children: [
                Sky(hour: hour, dim: dim, horizon: .62, peak: .4),
                RepaintBoundary(child: CustomPaint(painter: _FarPainter(tone, .62))),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  // The newest trees stand on the right, so start there.
                  reverse: true,
                  physics: const BouncingScrollPhysics(),
                  child: GestureDetector(
                    onTapUp: (d) => _tap(d.localPosition, spots),
                    excludeFromSemantics: true,
                    child: SizedBox.fromSize(
                      size: size,
                      child: Stack(children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: GroveField(trees: trees, spots: spots, tone: tone, time: time, colorOf: (c) => Hues.toneSolid(table.course(c).tone), ground: ground, chosen: _chosen),
                            ),
                          ),
                        ),
                        for (final s in spots)
                          Positioned.fromRect(
                            rect: Rect.fromLTWH(s.base.dx - 24, s.base.dy - s.height * .9, 48, s.height * .9),
                            child: Semantics(
                              button: true,
                              label: _about(trees[s.index], table, now),
                              onTap: () => setState(() => _chosen = s.index),
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  top: pad.top + 8,
                  child: RoundButton(Icons.arrow_back_rounded, label: 'Back', fill: tone.ink.withValues(alpha: .14), ink: tone.ink, onTap: () => Navigator.of(context).maybePop()),
                ),
                Positioned(
                  left: Gap.page,
                  right: Gap.page,
                  top: pad.top + 66,
                  child: IgnorePointer(
                    child: SceneTitle(
                      trees.isEmpty ? 'An empty field' : Fmt.plural(trees.length, 'tree'),
                      above: 'Focus grove',
                      below: trees.isEmpty ? 'The first tree takes 25 minutes' : '${Fmt.span(Duration(minutes: grove.minutesTotal))} of quiet work, ${Fmt.plural(grove.streak, 'day')} in a row',
                      ink: tone.ink,
                    ),
                  ),
                ),
              ]);
            }),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(Gap.page, 16, Gap.page, pad.bottom < 14 ? 14 : pad.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Swap(
                child: SizedBox(
                  key: ValueKey(_chosen),
                  width: double.infinity,
                  child: Text(
                    picked == null ? (trees.isEmpty ? 'Tall trees took longer. Colours are courses.' : 'Tall trees took longer. Tap one to see what it was for.') : _about(picked, table, now),
                    style: T.lead.tint(h.ink),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              CampusButton('Plant a tree', icon: Icons.park_rounded, onTap: () => context.push(const FocusPage())),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _about((int, DateTime, String) t, TimetableStore table, DateTime now) => '${table.course(t.$3).name}, ${t.$1} minutes, ${Fmt.dayTimeIn(t.$2, now)}';
}

/// Hills behind the grove. They stay put while the field scrolls.
class _FarPainter extends CustomPainter {
  _FarPainter(this.tone, this.y);
  final SkyTone tone;
  final double y;

  @override
  void paint(Canvas canvas, Size size) => paintHills(canvas, size, tone, y: size.height * (y + .02), seed: 8);

  @override
  bool shouldRepaint(_FarPainter old) => old.tone != tone || old.y != y;
}
