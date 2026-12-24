import 'dart:math' as math;

import '../../../core/core.dart';

/// The front of a lecture hall. Whoever asks for leave stands there with a
/// bag; whoever steps in walks up to the board.
class LeaveScene extends StatelessWidget {
  const LeaveScene({super.key, required this.asker, required this.cover, required this.gone, required this.board, required this.clear});
  final Person asker;
  final Person? cover;

  /// The leave is granted and they are on their way.
  final bool gone;

  /// What the chalk says: a heading and a line.
  final (String, String) board;
  final double clear;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight, light = IndoorLight.of(context);
        final floor = h - math.max(24, (h - clear) * .13);
        final tall = math.min(138.0, (floor - clear) * .86);
        return Stack(fit: StackFit.expand, children: [
          RepaintBoundary(child: CustomPaint(painter: _HallPainter(light, clear: clear, floor: floor))),
          Positioned.fromRect(
            rect: _HallPainter.boardOf(Size(w, h), clear, floor).deflate(12),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: Swap(
                alignment: Alignment.topLeft,
                // Chalk shrinks until it fits, as it does on a real board.
                child: FittedBox(
                  key: ValueKey(board),
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 128,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(board.$1, style: T.lead.size(17).tint(const Color(0xFFFFF4E2))),
                      const SizedBox(height: 4),
                      Text(board.$2, style: T.small.tint(const Color(0xDDFFF4E2))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          SceneFigure(asker.face, seed: stableHash(asker.id), at: Offset(gone ? -tall * .5 : w * .15, floor + 6), height: tall, bag: const Color(0xFFB72A63), leaves: gone, label: asker.styled),
          if (cover case final c?) _Arriving(c, key: ValueKey(c.id), from: Offset(w + tall * .4, floor + 6), to: Offset(w * .84, floor + 6), height: tall),
        ]);
      });
}

/// Comes in from the side when first shown.
class _Arriving extends StatefulWidget {
  const _Arriving(this.who, {super.key, required this.from, required this.to, required this.height});
  final Person who;
  final Offset from;
  final Offset to;
  final double height;

  @override
  State<_Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<_Arriving> {
  bool _in = false;

  @override
  void initState() {
    super.initState();
    afterFrame(this, () => setState(() => _in = true));
  }

  @override
  Widget build(BuildContext context) => SceneFigure(
        widget.who.face,
        seed: stableHash(widget.who.id),
        at: _in ? widget.to : widget.from,
        height: widget.height,
        raise: _in ? .62 : 0,
        held: (canvas) => canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -16, 6, 18), const Radius.circular(3)), Paint()..color = const Color(0xFFFFF4E2)),
        label: '${widget.who.styled} would step in',
      );
}

class _HallPainter extends CustomPainter {
  _HallPainter(this.light, {required this.clear, required this.floor});
  final IndoorLight light;
  final double clear;
  final double floor;

  static Rect boardOf(Size size, double clear, double floor) => Rect.fromLTRB(size.width * .29, clear + 18, size.width * .71, floor - (floor - clear) * .3);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFF3CBB0)))
      ..drawRect(Rect.fromLTRB(0, floor - (floor - clear) * .24, w, floor), p..color = light.wall(const Color(0xFFD98C74)))
      ..drawRect(Rect.fromLTRB(0, floor - (floor - clear) * .26, w, floor - (floor - clear) * .24), p..color = light.wall(const Color(0xFFFFF4E2)))
      ..drawRect(Rect.fromLTRB(0, floor - 5, w, h), p..color = light.wall(const Color(0xFFA9604A)))
      ..drawRect(Rect.fromLTRB(0, floor - 5, w, floor), p..color = light.wall(const Color(0xFF8A4A3C)));
    // Sun from a window that is out of the picture.
    if (!light.night) {
      canvas.drawPath(Path()..addPolygon([Offset(w * .04, clear + 6), Offset(w * .2, clear + 6), Offset(w * .3, floor), Offset(w * .06, floor)], true), p..color = const Color(0x38FFF4E2));
    }
    final board = boardOf(size, clear, floor);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(board.inflate(6).shift(const Offset(3, 5)), const Radius.circular(5)), p..color = const Color(0x33150A1E))
      ..drawRRect(RRect.fromRectAndRadius(board.inflate(6), const Radius.circular(5)), p..color = light.on(const Color(0xFF9A5B3A)))
      ..drawRect(board, p..color = light.on(const Color(0xFF1F5A4C)))
      // Where yesterday's class was wiped off.
      ..drawOval(Rect.fromLTWH(board.left + board.width * .3, board.bottom - board.height * .34, board.width * .6, board.height * .24), p..color = const Color(0x14FFF4E2))
      ..drawRect(Rect.fromLTRB(board.left - 6, board.bottom + 6, board.right + 6, board.bottom + 11), p..color = light.on(const Color(0xFF7C4530)));
    for (final (i, c) in const [Color(0xFFFFF4E2), Color(0xFFFFD66B), Color(0xFFFF9FC0)].indexed) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(board.left + 6 + i * 13, board.bottom + 3, 10, 3.6), const Radius.circular(2)), p..color = light.on(c));
    }
    // The low table in front of the board.
    final table = Rect.fromLTRB(w * .36, floor - (floor - clear) * .2, w * .64, floor + 7);
    canvas
      ..drawRect(Rect.fromLTRB(table.left + 6, table.top + 6, table.left + 13, table.bottom), p..color = light.on(const Color(0xFF6A3A2C)))
      ..drawRect(Rect.fromLTRB(table.right - 13, table.top + 6, table.right - 6, table.bottom), p..color = light.on(const Color(0xFF6A3A2C)))
      ..drawRect(Rect.fromLTRB(table.left + 6, table.top + 6, table.right - 6, table.top + 16), p..color = light.on(const Color(0xFF8C4F38)))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(table.left, table.top, table.right, table.top + 7), const Radius.circular(2)), p..color = light.on(const Color(0xFFC07A4F)))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(table.right - 38, table.top - 6, table.right - 10, table.top), const Radius.circular(1.5)), p..color = light.on(const Color(0xFF3553B4)))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(table.right - 36, table.top - 11, table.right - 12, table.top - 6), const Radius.circular(1.5)), p..color = light.on(const Color(0xFFEDD6A8)));
  }

  @override
  bool shouldRepaint(_HallPainter old) => old.light != light || old.clear != clear || old.floor != floor;
}
