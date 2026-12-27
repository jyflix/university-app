import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../core/core.dart';

/// The inside of the booth: the board where the passes of expected guests hang
/// on brass hooks. Pull one down and its guest is let in.
class HookBoard extends StatelessWidget {
  const HookBoard({super.key, required this.clear, required this.guests, required this.onTake});

  /// Where the headline ends.
  final double clear;
  final List<Visitor> guests;
  final ValueChanged<Visitor> onTake;

  /// The distance from hook to hook, so that three passes fit on a small phone.
  static double _step(Rect board) => ((board.width - 20) / 3).clamp(92.0, 104.0);

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final now = context.watchNow();
    final tone = SkyTone.at(now.hour + now.minute / 60, dim: light.night ? .22 : 0);
    return LayoutBuilder(
      builder: (context, box) {
        final board = Rect.fromLTRB(
          Gap.page,
          clear + 14,
          box.maxWidth - Gap.page,
          box.maxHeight - 22,
        );
        final step = _step(board);
        final tall = math.min(board.height - 34, 150.0);
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _BoothPainter(board, light, tone, math.max(3, guests.length)),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: Rect.fromLTRB(board.left + 8, board.top + 6, board.right - 8, board.bottom - 4),
              child: guests.isEmpty
                  ? Center(
                      child: Text(
                        'Every hook is free',
                        style: T.label.tint(const Color(0xFFFFF4E2)),
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: math.max(board.width - 16, guests.length * step + 4),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final (i, v) in guests.indexed)
                              AnimatedPositioned(
                                key: ValueKey(v.id),
                                duration: context.motion(const Duration(milliseconds: 520)),
                                curve: Moves.ease,
                                left: 4 + i * step,
                                top: 0,
                                width: step - 8,
                                height: tall + 20,
                                child: _Badge(v, tall: tall, light: light, onTake: () => onTake(v)),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// A lilac pass on its string. It swings, and comes off when pulled down.
class _Badge extends StatefulWidget {
  const _Badge(this.guest, {required this.tall, required this.light, required this.onTake});
  final Visitor guest;
  final double tall;
  final IndoorLight light;
  final VoidCallback onTake;

  @override
  State<_Badge> createState() => _BadgeState();
}

class _BadgeState extends State<_Badge> with SingleTickerProviderStateMixin {
  late final _pull = AnimationController.unbounded(vsync: this);
  bool _off = false;

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  /// Pulls the pass down. After the first 20 pixels it follows the finger only
  /// about half as fast, as if the hook held on to it.
  void _drag(DragUpdateDetails d) {
    if (!_off) _pull.value = math.max(0, _pull.value + d.delta.dy * (_pull.value > 20 ? .55 : 1));
  }

  void _end(DragEndDetails d) {
    if (_off) return;
    if (_pull.value > 34) {
      _off = true;
      Buzz.thud(context);
      _pull
          .animateTo(
            widget.tall * 2.2,
            duration:
                context.motion(const Duration(milliseconds: 260)) + const Duration(milliseconds: 1),
            curve: Curves.easeInCubic,
          )
          .whenComplete(widget.onTake);
    } else {
      _pull.animateTo(0, duration: const Duration(milliseconds: 560), curve: Curves.elasticOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.guest;
    final seed = stableHash(v.id) % 97;
    final now = context.campus.clock.now, late = now.isAfter(v.expectedAt);
    final face = math.min(62.0, widget.tall * .42);
    return Semantics(
      customSemanticsActions: {CustomSemanticsAction(label: 'Let ${v.short} in'): widget.onTake},
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          PullDown: GestureRecognizerFactoryWithHandlers<PullDown>(
            PullDown.new,
            (r) => r
              ..onUpdate = _drag
              ..onEnd = _end,
          ),
        },
        child: Sway(
          also: _pull,
          pivot: Alignment.topCenter,
          slide: (_) => Offset(0, _pull.value),
          turn: context.calm ? null : (t) => math.sin(t * 1.1 + seed) * .025,
          child: Press(
            onTap: () => context.openLink(AppLink(LinkKind.visitor, v.id)),
            label: '${v.name}, expected ${Fmt.dayTimeIn(v.expectedAt, now)}',
            hint: 'Opens the pass',
            child: CustomPaint(
              painter: _StringPainter(widget.light),
              child: Padding(
                padding: const EdgeInsets.only(top: 27),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: Paper.lilac.of(context),
                    shape: Corners.soft(11),
                  ),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 13, 6, 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ExcludeSemantics(
                          child: SizedBox(
                            width: 82,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FaceAvatar(v.face, size: face, seed: seed),
                                const SizedBox(height: 4),
                                Text(
                                  v.short,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.label.size(14).tint(Hues.slipInk),
                                ),
                                Text(
                                  sameDay(v.expectedAt, now)
                                      ? Fmt.time(v.expectedAt)
                                      : Fmt.dayIn(v.expectedAt, now),
                                  maxLines: 1,
                                  style: T.figureSmall
                                      .size(14)
                                      .tint(late ? Hues.stampRed : Hues.slipInkSoft),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StringPainter extends CustomPainter {
  _StringPainter(this.light);
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = light.on(const Color(0xFF2B4C9B));
    canvas.drawPath(
      Path()
        ..moveTo(x, 8)
        ..lineTo(x - 13, 33)
        ..moveTo(x, 8)
        ..lineTo(x + 13, 33),
      p,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => old.light != light;
}

class _BoothPainter extends CustomPainter {
  _BoothPainter(this.board, this.light, this.tone, this.hooks);
  final Rect board;
  final IndoorLight light;
  final SkyTone tone;
  final int hooks;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFCFDDF2)))
      ..drawRect(
        Rect.fromLTRB(0, board.top + board.height * .62, size.width, size.height),
        p..color = light.wall(const Color(0xFF8FA6D6)),
      )
      ..drawRect(
        Rect.fromLTRB(
          0,
          board.top + board.height * .62,
          size.width,
          board.top + board.height * .62 + 4,
        ),
        p..color = light.wall(const Color(0xFF6E88C2)),
      );
    // The board, screwed to the wall.
    final wood = light.on(const Color(0xFF9A6238)), dark = light.on(const Color(0xFF7D4C29));
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(board.shift(const Offset(0, 6)), const Radius.circular(12)),
        p..color = const Color(0xFF1C1030).withValues(alpha: .18),
      )
      ..drawRRect(RRect.fromRectAndRadius(board, const Radius.circular(12)), p..color = wood);
    final grain = Paint()
      ..color = dark
      ..strokeWidth = 1.4;
    for (var i = 1; i < 4; i++) {
      final y = board.top + board.height * i / 4;
      canvas.drawLine(Offset(board.left + 6, y), Offset(board.right - 6, y), grain);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        board.left + 10,
        board.top + 9,
        board.right - 10,
        board.top + 17,
        const Radius.circular(4),
      ),
      p..color = dark,
    );
    for (var i = 0; i < hooks; i++) {
      final x = board.left + 12 + i * HookBoard._step(board) + (HookBoard._step(board) - 8) / 2;
      if (x > board.right - 12) break;
      canvas
        ..drawCircle(Offset(x, board.top + 13), 6.5, p..color = light.on(const Color(0xFFF2C14E)))
        ..drawCircle(
          Offset(x - 1, board.top + 12),
          3,
          p..color = light.on(const Color(0xFFFFE9A8)),
        );
    }
  }

  @override
  bool shouldRepaint(_BoothPainter old) =>
      old.board != board || old.light != light || old.tone != tone || old.hooks != hooks;
}
