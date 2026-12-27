import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/blackboard/drawing.dart';
import '../ask/ask_page.dart';
import '../blackboard/blackboard_page.dart';
import '../hall/hall_palette.dart';
import 'pick_page.dart';

/// What to do with a class in the room: put someone in the spotlight, ask
/// everybody at once, or draw on the board and keep it for them.
class ToolTiles extends StatelessWidget {
  const ToolTiles({super.key, required this.section});
  final String section;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Tile(
                'Pick someone',
                painter: _SpotPainter.new,
                onTap: () => context.push(PickPage(section)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Tile(
                'Ask the class',
                painter: _BarsPainter.new,
                onTap: () => context.push(AskPage(section: section)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _BoardTile(section),
    ],
  );
}

/// The board of the class that is on or was the last, with what was kept of it.
class _BoardTile extends StatelessWidget {
  const _BoardTile(this.section);
  final String section;

  /// Least height of the tile, and the height of the drawing on it.
  static const _high = 126.0, _picture = 112.0;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final s = context.watch<TimetableStore>().teacherLast(context.me.id, section, now);
    if (s == null) return const SizedBox.shrink();
    final boards = context.watch<BlackboardStore>();
    final kept = boards.forSession(s.id);
    final shown =
        kept ?? boards.forSection(section).where((b) => b.$2.course == s.course).firstOrNull?.$1;
    final look = BoardLook.of(context);
    return Press(
      onTap: () => context.push(BlackboardPage(s.id)),
      give: .98,
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: Corners.soft(22)),
        child: CustomPaint(
          painter: SlatePainter(look),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _high, minWidth: double.infinity),
            child: Stack(
              alignment: Alignment.bottomLeft,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    15,
                    13,
                    shown == null ? 15 : _picture * Blackboard.wide / Blackboard.high + 24,
                    13,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Blackboard',
                          style: T.lead.weight(680).tint(HallPalette.chalk),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        kept == null
                            ? 'Draw once, all of $section have it'
                            : 'Kept from ${Fmt.dayIn(s.start, now)}',
                        style: T.small.tint(HallPalette.chalk.withValues(alpha: .86)),
                      ),
                    ],
                  ),
                ),
                if (shown != null)
                  Positioned(
                    right: 14,
                    bottom: (_high - _picture) / 2,
                    height: _picture,
                    child: AspectRatio(
                      aspectRatio: Blackboard.wide / Blackboard.high,
                      child: Opacity(
                        opacity: kept == null ? .5 : 1,
                        child: RepaintBoundary(child: CustomPaint(painter: SmallDrawing(shown))),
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

class _Tile extends StatelessWidget {
  const _Tile(this.label, {required this.painter, required this.onTap});
  final String label;
  final CustomPainter Function(HallPalette look, ValueNotifier<double> time) painter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    tilt: true,
    child: ClipPath(
      clipper: ShapeBorderClipper(shape: Corners.soft(22)),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: painter(HallPalette.of(context), Ambient.of(context)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 134, minWidth: double.infinity),
            child: Align(
              alignment: Alignment.bottomLeft,
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 98, 12, 13),
                child: Text(label, style: T.lead.weight(680).tint(HallPalette.chalk)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A lamp wandering over a row of heads in a dark hall.
class _SpotPainter extends CustomPainter {
  _SpotPainter(this.look, this.time) : super(repaint: time);
  final HallPalette look;
  final ValueNotifier<double> time;

  static const _faces = [
    Face(skin: 3, hair: Hair.curls, wear: 1),
    Face(skin: 1, hair: Hair.braid, wear: 6),
    Face(skin: 2, hair: Hair.side, wear: 5, glasses: true),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final p = Paint();
    const desk = 88.0;
    canvas.drawRect(Offset.zero & size, p..color = const Color(0xFF38203F));
    // It rests on one of them, then swings to the next: 0, 1, 2, 1 and again.
    const round = [0, 1, 2, 1];
    final t = time.value * .45 + .1;
    final go = Curves.easeInOut.transform(((t % 1 - .74) / .26).clamp(0, 1));
    final x = w * (.2 + .3 * (round[t.floor() % 4] * (1 - go) + round[(t.floor() + 1) % 4] * go));
    final cone = Path()
      ..moveTo(w * .5 - 7, -4)
      ..lineTo(w * .5 + 7, -4)
      ..lineTo(x + 31, desk)
      ..lineTo(x - 31, desk)
      ..close();
    canvas.drawPath(cone, p..color = const Color(0xFFFFE3A0).withValues(alpha: .34));
    for (final (i, f) in _faces.indexed) {
      final c = w * (.2 + .3 * i);
      final near = (1 - (c - x).abs() / (w * .24)).clamp(0.0, 1.0);
      canvas
        ..save()
        ..translate(c - 32, desk - 58 - 5 * near)
        ..scale(.64);
      paintFace(canvas, f, fine: false);
      canvas.restore();
    }
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Rect.fromLTRB(0, 0, w, desk))
          ..addPath(cone, Offset.zero),
        p..color = const Color(0xFF38203F).withValues(alpha: .74),
      )
      ..drawRect(Rect.fromLTRB(0, desk, w, size.height), p..color = look.riser)
      ..drawRect(Rect.fromLTRB(0, desk, w, desk + 5), p..color = look.bench)
      ..drawRect(
        Rect.fromLTRB(0, desk + 5, w, size.height),
        p..color = const Color(0xFF38203F).withValues(alpha: .45),
      );
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.look != look;
}

/// Chalk bars that go up and down as if votes were coming in.
class _BarsPainter extends CustomPainter {
  _BarsPainter(this.look, this.time) : super(repaint: time);
  final HallPalette look;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = look.board);
    final chalk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const floor = 84.0;
    for (final (i, base) in const [.42, .95, .62].indexed) {
      final h = 58 * (base + .06 * math.sin(time.value * .9 + i * 2));
      final l = w * (.14 + .26 * i), r = l + w * .18;
      chalk.color = i == 1 ? HallPalette.yellowChalk : HallPalette.chalk;
      canvas.drawPath(
        Path()
          ..moveTo(l, floor)
          ..lineTo(l + 1, floor - h)
          ..lineTo(r, floor - h + 1)
          ..lineTo(r - 1, floor),
        chalk,
      );
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(l, floor - h, r, floor));
      chalk.strokeWidth = 1.5;
      for (var y = floor + 20; y > floor - h - 6; y -= 7) {
        canvas.drawLine(Offset(l, y), Offset(r, y - 17), chalk);
      }
      chalk.strokeWidth = 2.2;
      canvas.restore();
    }
    canvas.drawLine(
      Offset(w * .08, floor),
      Offset(w * .9, floor + 1),
      chalk..color = HallPalette.chalk,
    );
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.look != look;
}
