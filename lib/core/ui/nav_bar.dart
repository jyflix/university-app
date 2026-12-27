import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../blossom/blossom_painter.dart';
import '../blossom/blossom_spec.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import 'buttons.dart';

/// One tab in the [BloomNavBar], with a count on it when [badge] is above zero.
class NavItem {
  const NavItem(this.label, this.icon, this.activeIcon, {this.badge = 0});
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badge;
}

/// The tab bar. The role's flower rolls along it, turning as it goes, and
/// stops behind the tab you picked.
class BloomNavBar extends StatefulWidget {
  const BloomNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    required this.flower,
  });
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  final BlossomSpec flower;

  @override
  State<BloomNavBar> createState() => _BloomNavBarState();
}

class _BloomNavBarState extends State<BloomNavBar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
    value: 1,
  );
  late double _from = widget.index.toDouble();

  double get _at =>
      _from + (widget.index - _from) * const SpringCurve(bounce: .3).transform(_c.value);

  @override
  void didUpdateWidget(BloomNavBar old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _from = _from + (old.index - _from) * const SpringCurve(bounce: .3).transform(_c.value);
    context.calm ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final bottom = MediaQuery.paddingOf(context).bottom;
    const flower = 50.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: h.paper,
        border: Border(top: BorderSide(color: h.line)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: math.max(8, bottom - 6), top: 7),
        // Tab labels stay one line, so they grow less than body text.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / widget.items.length;
              return Stack(
                children: [
                  AnimatedBuilder(
                    animation: _c,
                    // It turns as it moves, like a wheel.
                    builder: (_, _) => Transform.translate(
                      offset: Offset(slot * (_at + .5) - flower / 2, 0),
                      child: CustomPaint(
                        size: const Size.square(flower),
                        painter: _RollingFlower(
                          widget.flower,
                          _at * slot / (math.pi * flower),
                          h.bloom,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, item) in widget.items.indexed)
                        Expanded(child: _tab(context, i, item)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i, NavItem item) {
    final h = context.hues;
    // How near the flower is to this tab: 1 when it is there, 0 when it is a
    // whole tab away or more.
    Widget near(Widget Function(double t) draw) => AnimatedBuilder(
      animation: _c,
      builder: (_, _) => draw((1 - (_at - i).abs()).clamp(0.0, 1.0)),
    );
    return Press(
      onTap: () => widget.onTap(i),
      give: .9,
      selected: i == widget.index,
      label: item.badge > 0 ? '${item.label}, ${item.badge} new' : item.label,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 50,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  near(
                    (t) => Icon(
                      t > .5 ? item.activeIcon : item.icon,
                      size: 25,
                      color: Color.lerp(h.inkSoft, h.onBloom, ((t - .35) / .5).clamp(0, 1)),
                    ),
                  ),
                  Positioned(left: 14, bottom: 26, child: CountBadge(item.badge)),
                ],
              ),
            ),
            near(
              (t) => Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T
                    .style(13, 520 + 200 * t, width: 94 + 10 * t, height: 1.2)
                    .tint(Color.lerp(h.inkSoft, h.ink, t)!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RollingFlower extends CustomPainter {
  _RollingFlower(this.flower, this.turn, this.color);
  final BlossomSpec flower;
  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas
      ..translate(r, r)
      ..drawPath(blossomOutline(flower, r, spin: turn, heart: .62), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RollingFlower old) =>
      old.turn != turn || old.color != color || old.flower != flower;
}
