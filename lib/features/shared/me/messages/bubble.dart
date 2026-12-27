import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../../../core/core.dart';

/// One message. Yours sits on the right in your colour, theirs on the left on
/// paper. Messages sent in one go share their inner corners.
class Bubble extends StatefulWidget {
  const Bubble(
    this.text, {
    super.key,
    required this.mine,
    required this.first,
    this.fresh = false,
    this.from,
  });
  final String text;
  final bool mine;

  /// Whether it is the first of several messages in a row by the same person.
  final bool first;

  /// Whether it has just arrived, and so moves into place.
  final bool fresh;

  /// Where your words were on the screen before you sent them. The bubble
  /// grows out of it.
  final Rect? from;

  @override
  State<Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<Bubble> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    value: widget.fresh ? 0 : 1,
  );
  final _box = GlobalKey();

  /// Where the bubble starts, measured from its final place: how far away the
  /// left and right edges of the field are, and how far down it is.
  ({double left, double right, double down})? _start;

  @override
  void initState() {
    super.initState();
    if (!widget.fresh) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.calm) {
        _c.value = 1;
        return;
      }
      if (widget.from case final from?) {
        final box = _box.currentContext!.findRenderObject()! as RenderBox;
        final here = box.localToGlobal(Offset.zero) & box.size;
        // The row has no height yet, so its bottom edge is the one to trust.
        final row = context.findRenderObject()! as RenderBox;
        final foot = row.localToGlobal(Offset(0, row.size.height)).dy;
        _start = (
          left: from.left - here.left,
          right: from.right - here.right,
          down: from.bottom - foot,
        );
      }
      _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final mine = widget.mine;
    final fill = mine ? h.bloom : (h.dark ? h.well : h.paper);
    final ink = mine ? h.onBloom : h.ink;
    const round = Radius.circular(20), tight = Radius.circular(6);
    final shape = mine
        ? BorderRadius.only(
            topLeft: round,
            bottomLeft: round,
            topRight: widget.first ? round : tight,
            bottomRight: tight,
          )
        : BorderRadius.only(
            topRight: round,
            bottomRight: round,
            topLeft: widget.first ? round : tight,
            bottomLeft: tight,
          );
    final words = Text(widget.text, style: T.body.size(16).weight(mine ? 520 : 460).tint(ink));
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = _c.value;
        final t = Moves.spring.transform(v);
        final s = _start;
        final fly = s != null && v < 1;
        final body = Padding(
          padding: const EdgeInsets.fromLTRB(15, 9, 15, 10),
          child: fly
              ? Transform.translate(offset: Offset(s.left * (1 - t), 0), child: words)
              : words,
        );
        Widget bubble = CustomPaint(
          key: _box,
          painter: _BubblePainter(
            fly ? Color.lerp(h.well, fill, Curves.easeOut.transform((v * 2).clamp(0, 1)))! : fill,
            shape,
            fly ? s.left * (1 - t) : 0,
            fly ? s.right * (1 - t) : 0,
          ),
          child: body,
        );
        if (v < 1) {
          if (fly) {
            bubble = Transform.translate(offset: Offset(0, s.down * (1 - t)), child: bubble);
          } else if (widget.from != null) {
            // Invisible for one frame, in which it is measured.
            bubble = Opacity(opacity: 0, child: bubble);
          } else {
            // Pops out of the side of whoever wrote it.
            bubble = Transform.scale(
              alignment: mine ? Alignment.bottomRight : Alignment.bottomLeft,
              scale: lerpDouble(.4, 1, t),
              child: Opacity(opacity: (v * 4).clamp(0, 1), child: bubble),
            );
          }
        }
        return Align(
          alignment: mine ? Alignment.bottomRight : Alignment.bottomLeft,
          heightFactor: v < 1 ? math.max(0, Moves.calm.transform((v * 1.7).clamp(0, 1))) : 1,
          child: Padding(
            padding: EdgeInsets.only(top: widget.first ? 0 : 3),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
              child: bubble,
            ),
          ),
        );
      },
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color, this.shape, this.left, this.right);
  final Color color;
  final BorderRadius shape;

  /// How far the edges stand from their final place.
  final double left;
  final double right;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    shape.toRRect(Rect.fromLTRB(left, 0, size.width + right, size.height)),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.color != color || old.shape != shape || old.left != left || old.right != right;
}
