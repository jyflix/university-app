import 'dart:math' as math;

import '../../../core/core.dart';
import 'paper_art.dart';

/// The pocket at the back of the folder. A paper that arrives flies in and
/// drops behind the flap, and its line on the list gets a tick in pen.
class PaperPocket extends StatelessWidget {
  const PaperPocket(this.a, {super.key, required this.onSet});
  final Applicant a;
  final void Function(String paper, bool received) onSet;

  /// How much of a sheet sticks out of the pocket.
  static const _shows = 80.0;

  @override
  Widget build(BuildContext context) {
    final buff = Paper.buff.of(context);
    final flap = Color.lerp(buff, const Color(0xFF9A6A2C), .2)!;
    final open = !a.withdrawn && a.stage != Stage.enrolled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _shows + 8,
          child: LayoutBuilder(
            builder: (context, box) {
              final step =
                  (box.maxWidth - PaperArt.size.width - 20) /
                  (AdmissionStore.paperNames.length - 1);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, name) in AdmissionStore.paperNames.indexed)
                    Positioned(
                      left: 10 + i * step,
                      top: 8.0 + (i * 5 % 9),
                      child: _Sheet(
                        a,
                        kind: i,
                        inside: a.papers[name] ?? false,
                        onTap: open ? () => onSet(name, !(a.papers[name] ?? false)) : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        CustomPaint(
          painter: _FlapPainter(flap),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
            child: Column(
              children: [
                for (final (i, name) in AdmissionStore.paperNames.indexed) ...[
                  if (i > 0) const DottedRule(),
                  _Line(
                    name,
                    inside: a.papers[name] ?? false,
                    onTap: open ? () => onSet(name, !(a.papers[name] ?? false)) : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One paper in the pocket, or its dashed outline while it is missing. When that
/// changes, the paper flies in or out.
class _Sheet extends StatefulWidget {
  const _Sheet(this.a, {required this.kind, required this.inside, required this.onTap});
  final Applicant a;
  final int kind;
  final bool inside;
  final VoidCallback? onTap;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
    reverseDuration: const Duration(milliseconds: 420),
    value: widget.inside ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Sheet old) {
    super.didUpdateWidget(old);
    if (old.inside == widget.inside) return;
    if (context.calm) {
      _c.value = widget.inside ? 1 : 0;
    } else {
      widget.inside ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _c,
        child: RepaintBoundary(
          child: CustomPaint(size: PaperArt.size, painter: PaperArt(widget.kind, widget.a)),
        ),
        builder: (context, child) {
          final t = _c.value;
          const gap = CustomPaint(size: PaperArt.size, painter: MissingPaper());
          if (t == 0) return gap;
          // It comes over the top of the folder, hangs for a moment, and
          // drops in.
          final over = Curves.easeOutCubic.transform((t / .62).clamp(0, 1));
          final drop = t < .62 ? 0.0 : Moves.bouncy.transform((t - .62) / .38);
          final sheet = Transform.translate(
            offset: Offset(150 * (1 - over), -150 * (1 - over) - 46 * (1 - drop)),
            child: Transform.rotate(
              angle: (1 - over) * .7 + (widget.kind.isEven ? -.03 : .035),
              child: Opacity(opacity: (t * 6).clamp(0, 1), child: child),
            ),
          );
          return t == 1 ? sheet : Stack(clipBehavior: Clip.none, children: [gap, sheet]);
        },
      ),
    ),
  );
}

/// A name on the printed list, with its box.
class _Line extends StatelessWidget {
  const _Line(this.name, {required this.inside, required this.onTap});
  final String name;
  final bool inside;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    give: .98,
    selected: inside,
    label: name,
    hint: inside ? 'Takes it out' : 'Puts it in the folder',
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: inside ? 1 : 0),
            duration: context.motion(Duration(milliseconds: inside ? 900 : 160)),
            // The pen waits until the paper has dropped in.
            curve: inside ? const Interval(.68, 1) : Curves.linear,
            builder: (_, t, _) =>
                CustomPaint(size: const Size.square(22), painter: _TickPainter(t)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: ExcludeSemantics(
              child: Text(name, style: T.body.weight(inside ? 560 : 520).tint(Hues.slipInk)),
            ),
          ),
          if (!inside && onTap != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: ShapeDecoration(color: Hues.slipInk, shape: Corners.soft(11)),
              child: Text('Receive', style: T.label.size(13.5).tint(const Color(0xFFFFF4E2))),
            ),
        ],
      ),
    ),
  );
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRRect(
        RRect.fromLTRBR(2, 3, 19, 20, const Radius.circular(3)),
        Paint()..color = const Color(0x8CFFFFFF),
      )
      ..drawRRect(
        RRect.fromLTRBR(2, 3, 19, 20, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF7A5A2C),
      );
    if (t <= 0) return;
    final tick = Path()
      ..moveTo(5, 11)
      ..quadraticBezierTo(8, 14, 9.5, 17)
      ..quadraticBezierTo(14, 6, 22.5, -.5);
    final m = tick.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * math.min(1, t)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = dryInk,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.t != t;
}

/// The front of the pocket, cut away in the middle so a hand can get in.
class _FlapPainter extends CustomPainter {
  _FlapPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(w * .34, 0)
      ..cubicTo(w * .42, 0, w * .42, 9, w * .5, 9)
      ..cubicTo(w * .58, 9, w * .58, 0, w * .66, 0)
      ..lineTo(w, 0)
      ..lineTo(w, size.height - 5)
      ..quadraticBezierTo(w, size.height, w - 5, size.height)
      ..lineTo(5, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - 5)
      ..close();
    canvas
      ..drawPath(p.shift(const Offset(0, -2.5)), Paint()..color = const Color(0x2E2A1038))
      ..drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FlapPainter old) => old.color != color;
}
