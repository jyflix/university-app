import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import 'focus_page.dart';
import 'grove_field.dart';

/// Every tree the student has planted, in a field that scrolls sideways. A tap
/// on a tree tells what it was planted for.
class GrovePage extends StatefulWidget {
  const GrovePage({super.key, this.latest = false});

  /// Whether the newest tree is chosen from the start, because it was planted just
  /// now.
  final bool latest;

  @override
  State<GrovePage> createState() => _GrovePageState();
}

class _GrovePageState extends State<GrovePage> with TickerProviderStateMixin, InView {
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050));
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  /// Index of the chosen tree, or null. [_pin] stays set while the pin leaves.
  late int? _chosen = widget.latest && context.campus.grove.trees.isNotEmpty
      ? context.campus.grove.trees.length - 1
      : null;
  GrovePin? _pin;

  @override
  void arrived() {
    if (context.calm) {
      _rise.value = 1;
      _show();
    } else {
      _rise.forward().orCancel.then((_) => setState(_show), onError: (_) {});
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _move.dispose();
    super.dispose();
  }

  void _choose(int? tree) {
    if (tree == _chosen) tree = null;
    Buzz.tick(context);
    setState(() {
      _chosen = tree;
      _show();
    });
  }

  /// Sends the pin to the chosen tree, or up and away.
  void _show() {
    final at = _chosen,
        before = _move.isDismissed || _move.status == AnimationStatus.reverse ? null : _pin?.tree;
    if (at == null) {
      if (_pin != null) _pin = GrovePin(_pin!.tree, _move);
      context.calm ? _move.value = 0 : _move.reverse();
      return;
    }
    _pin = GrovePin(at, _move, from: before);
    context.calm ? _move.value = 1 : _move.forward(from: 0);
  }

  void _tap(Offset at, List<GroveSpot> spots) {
    int? hit;
    // The spots run from back to front, so where trees overlap the front one
    // is hit.
    for (final s in spots) {
      if ((at.dx - s.base.dx).abs() < s.height * .36 &&
          at.dy < s.base.dy + 14 &&
          at.dy > s.base.dy - s.height * .95) {
        hit = s.index;
      }
    }
    if (hit != null || _chosen != null) _choose(hit);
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
    final picked = _chosen == null || _chosen! >= trees.length ? null : trees[_chosen!];
    final (line, more) = switch (picked) {
      final t? => (table.course(t.$3).name, _when(t, now)),
      _ when trees.isEmpty => ('Longer makes a taller tree', 'Every course has its own colour'),
      _ => ('Tall trees took longer', 'Tap one to see what it was for'),
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: tone.darkSky),
      child: Scaffold(
        backgroundColor: h.ground,
        body: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = Size(
                    box.maxWidth > trees.length * 46.0 ? box.maxWidth : trees.length * 46.0,
                    box.maxHeight,
                  );
                  final ground = size.height * .62;
                  final spots = plantOut(
                    trees,
                    size,
                    ground: ground,
                    scale: (size.height / 560).clamp(.7, 1.25),
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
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
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: GroveField(
                                        trees: trees,
                                        spots: spots,
                                        tone: tone,
                                        time: Ambient.of(context),
                                        colorOf: (c) => Hues.toneSolid(table.course(c).tone),
                                        ground: ground,
                                        rise: _rise,
                                        pin: _pin,
                                      ),
                                    ),
                                  ),
                                ),
                                for (final s in spots)
                                  Positioned.fromRect(
                                    rect: Rect.fromLTWH(
                                      s.base.dx - 24,
                                      s.base.dy - s.height * .9,
                                      48,
                                      s.height * .9,
                                    ),
                                    child: Semantics(
                                      button: true,
                                      selected: s.index == _chosen,
                                      label:
                                          '${table.course(trees[s.index].$3).name}, ${_when(trees[s.index], now)}',
                                      onTap: () => _choose(s.index),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        top: pad.top + 8,
                        child: RoundButton(
                          Icons.arrow_back_rounded,
                          label: 'Back',
                          fill: tone.barInk.withValues(alpha: .14),
                          ink: tone.barInk,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        top: pad.top + 66,
                        child: IgnorePointer(
                          child: SceneTitle(
                            trees.isEmpty ? 'An empty field' : Fmt.plural(trees.length, 'tree'),
                            above: 'Focus grove',
                            below: trees.isEmpty
                                ? 'The first tree takes 25 minutes'
                                : '${Fmt.span(Duration(minutes: grove.minutesTotal))} of quiet work${grove.streak < 2 ? '' : ', ${grove.streak} days in a row'}',
                            ink: tone.ink,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                Gap.page,
                16,
                Gap.page,
                pad.bottom < 14 ? 14 : pad.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Swap(
                    child: Column(
                      key: ValueKey(_chosen),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.lead.tint(h.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          more,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body.tint(h.inkSoft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  CampusButton(
                    'Plant a tree',
                    icon: Icons.park_rounded,
                    onTap: () => context.push(const FocusPage()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _when((int, DateTime, String) t, DateTime now) =>
      '${t.$1} minutes, ${Fmt.dayTimeIn(t.$2, now)}';
}

/// Hills behind the grove. They stay put while the field scrolls.
class _FarPainter extends CustomPainter {
  _FarPainter(this.tone, this.y);
  final SkyTone tone;
  final double y;

  @override
  void paint(Canvas canvas, Size size) =>
      paintHills(canvas, size, tone, y: size.height * (y + .02), seed: 8);

  @override
  bool shouldRepaint(_FarPainter old) => old.tone != tone || old.y != y;
}
