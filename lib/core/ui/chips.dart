import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import '../motion/press.dart';

/// The colour of a [Pill]. [bloom] is the colour of the role.
enum PillTone { plain, bloom, good, warn, bad }

/// A short state: `Late`, `On the rail`, `3 left`.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tone = PillTone.plain, this.icon});
  final String text;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final (fill, ink) = switch (tone) {
      PillTone.plain => (h.well, h.inkSoft),
      PillTone.bloom => (h.bloomWash, h.bloomText),
      PillTone.good => (h.goodWash, h.good),
      PillTone.warn => (h.warnWash, h.warn),
      PillTone.bad => (h.badWash, h.bad),
    };
    return AnimatedContainer(
      duration: context.motion(Moves.brisk),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: ink), const SizedBox(width: 5)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.style(13, 640, width: 96, height: 1.15).tint(ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two to four choices side by side. The highlight stretches like a drop as it
/// moves from one to the next.
class ChoiceBar<V> extends StatefulWidget {
  const ChoiceBar({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.counts,
  });
  final Map<V, String> options;
  final V value;
  final ValueChanged<V> onChanged;

  /// Small numbers beside the labels.
  final Map<V, int>? counts;

  @override
  State<ChoiceBar<V>> createState() => _ChoiceBarState<V>();
}

class _ChoiceBarState<V> extends State<ChoiceBar<V>> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  late double _from = _index.toDouble();

  int get _index => widget.options.keys.toList().indexOf(widget.value);

  @override
  void didUpdateWidget(ChoiceBar<V> old) {
    super.didUpdateWidget(old);
    final before = old.options.keys.toList().indexOf(old.value);
    if (before == _index) return;
    // If nothing was chosen before, the highlight has nowhere to slide from.
    _from = (before < 0 ? _index : before).toDouble();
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
    final n = widget.options.length;
    // Four words side by side leave no room for larger text on a narrow phone,
    // and it looks odd when only the longest of them shrinks.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: n > 3 ? 1.05 : 1.3,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: h.well, shape: Corners.soft(17)),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              if (_index < 0) return child!;
              // The leading edge runs ahead, the trailing edge springs after it.
              final lead = Curves.easeOutCubic.transform(_c.value);
              final trail = Moves.spring.transform(Curves.easeIn.transform(_c.value));
              final to = _index.toDouble();
              final right = to >= _from;
              final l = _from + (to - _from) * (right ? trail : lead);
              final r = _from + (to - _from) * (right ? lead : trail) + 1;
              return CustomPaint(painter: _DropPainter(l / n, r / n, n, h.raised), child: child);
            },
            child: Row(
              children: [
                for (final (i, e) in widget.options.entries.indexed)
                  Expanded(
                    child: Press(
                      onTap: () => widget.onChanged(e.key),
                      give: .94,
                      selected: i == _index,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                            child: AnimatedDefaultTextStyle(
                              duration: context.motion(Moves.brisk),
                              style: T
                                  .style(
                                    14.5,
                                    i == _index ? 680 : 540,
                                    width: i == _index ? 102 : 96,
                                    height: 1.1,
                                  )
                                  .tint(i == _index ? h.ink : h.inkSoft),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(e.value, maxLines: 1),
                                    ),
                                  ),
                                  if ((widget.counts?[e.key] ?? 0) > 0) ...[
                                    const SizedBox(width: 5),
                                    Text(
                                      '${widget.counts![e.key]}',
                                      style: T
                                          .style(13, 700, width: 88, height: 1.1)
                                          .tint(h.bloomText),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  _DropPainter(this.left, this.right, this.count, this.color);
  final int count;
  final double left;
  final double right;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // It thins a little while it is stretched.
    final thin = ((right - left) * count - 1).clamp(0.0, 1.0) * 3.5;
    final r = Rect.fromLTRB(left * size.width, thin, right * size.width, size.height - thin);
    final shape = RSuperellipse.fromRectAndRadius(r, const Radius.circular(13.5));
    canvas
      ..drawRSuperellipse(
        shape.shift(const Offset(0, 1.5)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawRSuperellipse(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DropPainter old) =>
      old.left != left || old.right != right || old.color != color;
}

/// Loose choices that wrap, for forms and filters. One or many can be on.
class ChoiceWrap<V> extends StatelessWidget {
  const ChoiceWrap({
    super.key,
    required this.options,
    required this.isOn,
    required this.onTap,
    this.icons,
    this.scroll = false,
  });
  final Map<V, String> options;
  final bool Function(V) isOn;
  final ValueChanged<V> onTap;
  final Map<V, IconData>? icons;

  /// One row that scrolls sideways to the screen edge instead of wrapping.
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final e in options.entries)
        ChoicePill(e.value, icon: icons?[e.key], on: isOn(e.key), onTap: () => onTap(e.key)),
    ];
    if (!scroll) return Wrap(spacing: 8, runSpacing: 8, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (i, c) in chips.indexed)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
              child: c,
            ),
        ],
      ),
    );
  }
}

/// One choice of a [ChoiceWrap]. It is filled with the role's colour while it
/// is [on].
class ChoicePill extends StatelessWidget {
  const ChoicePill(this.label, {super.key, required this.on, required this.onTap, this.icon});
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final ink = on ? h.onBloom : h.ink;
    return Press(
      onTap: onTap,
      give: .93,
      selected: on,
      child: AnimatedContainer(
        duration: context.motion(Moves.brisk),
        curve: Moves.ease,
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(horizontal: on ? 18 : 15, vertical: 8),
        decoration: ShapeDecoration(
          color: on ? h.bloom : h.well,
          shape: Corners.soft(on ? 22 : 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: ink), const SizedBox(width: 7)],
            Flexible(
              child: Text(label, style: T.style(14.5, on ? 680 : 560, height: 1.15).tint(ink)),
            ),
          ],
        ),
      ),
    );
  }
}
