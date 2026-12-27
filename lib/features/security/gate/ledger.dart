import 'dart:math' as math;

import '../../../core/core.dart';

/// Paper and ink of the gate book, by day and by lamplight.
class LedgerLook {
  LedgerLook(BuildContext context) : dark = context.hues.dark;
  final bool dark;
  Color get paper => dark ? const Color(0xFFE9DDC6) : const Color(0xFFFBF3E2);
  Color get rule => const Color(0xFF7FA6C9).withValues(alpha: .5);
  Color get margin => const Color(0xFFD5463A).withValues(alpha: .55);
  Color get cloth => dark ? const Color(0xFF24356F) : const Color(0xFF2E468F);
  static const pen = Color(0xFF1B2E8A);
}

/// The measures of a page in the gate book: the margin with the face, the
/// column for a time, and the height of a line, which grows with the letters.
abstract final class LedgerPage {
  static const margin = 46.0, time = 66.0;
  static double row(BuildContext context) =>
      34 + 20 * (MediaQuery.textScalerOf(context).scale(10) / 10);
}

/// A few lines of the book, open on the desk. A new line writes itself at the
/// top and the others move down.
class Ledger extends StatelessWidget {
  const Ledger(this.entries, {super.key});
  final List<GateEntry> entries;

  @override
  Widget build(BuildContext context) {
    final look = LedgerLook(context);
    final high = LedgerPage.row(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: look.cloth, borderRadius: BorderRadius.circular(9)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(5, 5, 5, 7),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: ColoredBox(
            color: look.paper,
            child: CustomPaint(
              foregroundPainter: _MarginPainter(look.margin),
              child: Column(
                children: [
                  const LedgerHead(),
                  SizedBox(
                    height: high * entries.length,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final (i, e) in entries.indexed)
                          AnimatedPositioned(
                            key: ValueKey(e.id),
                            duration: context.motion(const Duration(milliseconds: 460)),
                            curve: Moves.ease,
                            left: 0,
                            right: 0,
                            top: high * i,
                            height: high,
                            child: LedgerRow(e, fresh: i == 0),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The red line down the page.
class _MarginPainter extends CustomPainter {
  const _MarginPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTWH(LedgerPage.margin, 0, 1.4, size.height),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_MarginPainter old) => old.color != color;
}

/// The printed head of a page: Name, Out and In.
class LedgerHead extends StatelessWidget {
  const LedgerHead({super.key});

  @override
  Widget build(BuildContext context) {
    final look = LedgerLook(context);
    final style = T.printed.size(12.5).tint(Hues.slipInkSoft);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: look.margin, width: 1.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(LedgerPage.margin + 11, 9, 8, 7),
        child: Row(
          children: [
            Expanded(child: Text('Name', style: style)),
            SizedBox(
              width: LedgerPage.time,
              child: Text('Out', textAlign: TextAlign.center, style: style),
            ),
            SizedBox(
              width: LedgerPage.time,
              child: Text('In', textAlign: TextAlign.center, style: style),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of the gate book, in blue pen on ruled paper. The time stands under
/// Out or In.
class LedgerRow extends StatelessWidget {
  const LedgerRow(this.entry, {super.key, this.fresh = false, this.onTap});
  final GateEntry entry;

  /// Whether the line writes itself while you watch. It only does so when the
  /// entry is less than 20 seconds old.
  final bool fresh;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = LedgerLook(context);
    final now = context.campus.clock.now;
    final who = context.campus.people.find(entry.personId);
    final side = entry.gate == University.sideGate;
    final sub = entry.note.isNotEmpty
        ? '${entry.note}${who == null ? ', visitor' : ''}'
        : (side ? University.sideGate : who?.section ?? who?.title ?? '');
    final time = Fmt.time(entry.at);
    final cell = Text(
      time,
      textAlign: TextAlign.center,
      maxLines: 1,
      style: T.figureSmall.size(15).tint(LedgerLook.pen),
    );
    final line = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: look.rule, width: 1.2)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: LedgerPage.margin,
            child: Center(
              child: who == null
                  ? const Icon(Icons.badge_rounded, size: 21, color: Hues.slipInkSoft)
                  : FaceAvatar.of(who, size: 30),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.lead.size(16).weight(580).width(94).tint(LedgerLook.pen),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.tiny.tint(Hues.slipInkSoft),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: LedgerPage.time,
            child: entry.into ? null : FittedBox(fit: BoxFit.scaleDown, child: cell),
          ),
          SizedBox(
            width: LedgerPage.time,
            child: entry.into ? FittedBox(fit: BoxFit.scaleDown, child: cell) : null,
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
    final written = fresh && now.difference(entry.at).inSeconds < 20 && !context.calm
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOutSine,
            builder: (context, t, child) => ClipRect(clipper: _Pen(t), child: child),
            child: line,
          )
        : line;
    final label = '${entry.name}, ${entry.into ? 'in' : 'out'} at $time';
    return onTap == null
        ? Semantics(label: label, excludeSemantics: true, child: written)
        : Press(
            onTap: onTap,
            give: .99,
            label: label,
            child: ExcludeSemantics(child: written),
          );
  }
}

/// Shows a line from the left up to the share [t], as if it were being written.
class _Pen extends CustomClipper<Rect> {
  _Pen(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, math.max(1, size.width * t), size.height);

  @override
  bool shouldReclip(_Pen old) => old.t != t;
}
