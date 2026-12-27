import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/core.dart';
import 'petal_fall.dart';

/// One thing the campus told you. New ones are whole slips of paper. Once read,
/// the paper folds down to a small square and the words stay on the page.
class MailRow extends StatefulWidget {
  const MailRow(
    this.item, {
    super.key,
    required this.read,
    required this.onRead,
    required this.onOpen,
  });
  final InboxItem item;

  /// Whether the message is read. It is passed apart from [item], because the
  /// item itself is changed and an old row could not be told from a new one.
  final bool read;
  final VoidCallback onRead;
  final VoidCallback onOpen;

  @override
  State<MailRow> createState() => _MailRowState();
}

class _MailRowState extends State<MailRow> with TickerProviderStateMixin {
  /// The size of the paper: 1 is a whole slip, 0 a small square.
  late final _paper = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: widget.read ? 0 : 1,
  );
  late final _slide = AnimationController.unbounded(vsync: this);
  final _mark = GlobalKey();
  bool _whole = false;
  bool _past = false;

  static const _enough = 82.0;

  @override
  void didUpdateWidget(MailRow old) {
    super.didUpdateWidget(old);
    if (old.read == widget.read) return;
    if (!widget.read || context.calm) {
      _paper.value = widget.read ? 0 : 1;
      return;
    }
    // The petals fall one after the other, from the top of the screen down.
    // Where each row stands is known once this frame is laid out.
    afterFrame(this, () {
      final y = (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
      Future<void>.delayed(Duration(milliseconds: _past ? 0 : (y.clamp(0, 900) * .5).round()), () {
        final mark = _mark.currentContext;
        if (!mounted || mark == null || !mark.mounted) return;
        PetalFall.drop(mark);
        _paper.reverse();
      });
    });
  }

  @override
  void dispose() {
    _paper.dispose();
    _slide.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    // The row follows the finger only heavily once it is far enough to count,
    // or when the message is read already.
    final heavy = widget.read || _slide.value.abs() > _enough;
    _slide.value += d.delta.dx * (heavy ? .3 : 1);
    final past = !widget.read && _slide.value.abs() >= _enough;
    if (past != _past) {
      Buzz.tick(context);
      setState(() => _past = past);
    }
  }

  void _drop(DragEndDetails d) {
    // _past stays true for a message read this way, so that its petal falls
    // without a delay.
    final read = _past && !widget.read;
    if (read) {
      Buzz.tap(context);
      widget.onRead();
    }
    if (context.calm) {
      _slide.value = 0;
    } else {
      _slide.animateWith(
        SpringSimulation(
          SpringDescription.withDurationAndBounce(
            duration: const Duration(milliseconds: 420),
            bounce: .18,
          ),
          _slide.value,
          0,
          d.primaryVelocity ?? 0,
          snapToEnd: true,
        ),
      );
    }
    _past = read;
  }

  /// Opens the page before the message is marked as read, so that the page still
  /// knows that there is news on it. Without a link the row unfolds instead.
  void _tap() {
    widget.item.link == null ? setState(() => _whole = !_whole) : widget.onOpen();
    if (!widget.read) widget.onRead();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final i = widget.item;
    final now = context.watchNow();
    final when = sameDay(i.at, now) ? Fmt.ago(i.at, now) : Fmt.time(i.at);
    return Semantics(
      customSemanticsActions: {
        if (!widget.read) const CustomSemanticsAction(label: 'Mark as read'): widget.onRead,
      },
      child: GestureDetector(
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: _drop,
        child: AnimatedBuilder(
          animation: Listenable.merge([_paper, _slide]),
          builder: (context, _) {
            final t = Curves.easeInOutCubic.transform(_paper.value);
            final x = _slide.value;
            final ink = Color.lerp(h.ink, Hues.slipInk, t)!;
            final soft = Color.lerp(h.inkSoft, Hues.slipInkSoft, t)!;
            return Stack(
              children: [
                if (!widget.read && x.abs() > 4)
                  Positioned.fill(
                    child: Align(
                      alignment: x > 0 ? Alignment.centerLeft : Alignment.centerRight,
                      child: Opacity(
                        opacity: (x.abs() / _enough).clamp(0, 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: _Verdict(past: _past),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(x, 0),
                  child: Transform.rotate(
                    angle: x * .00022,
                    child: Press(
                      onTap: _tap,
                      give: .985,
                      child: CustomPaint(
                        painter: _PaperPainter(i.glyph.paper.of(context), t, h.line),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(13, 13, 14, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(i.glyph.icon, size: 23, color: Hues.slipInk),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(i.title, style: T.lead.tint(ink)),
                                    const SizedBox(height: 2),
                                    Resize(
                                      alignment: Alignment.topLeft,
                                      child: Text(
                                        i.body,
                                        maxLines: _whole ? null : 2,
                                        overflow: _whole ? null : TextOverflow.ellipsis,
                                        style: T.small.tint(soft),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${when[0].toUpperCase()}${when.substring(1)}',
                                      style: T.tiny.tint(soft),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                key: _mark,
                                width: 18,
                                height: 24,
                                child: _paper.value == 1
                                    ? Semantics(label: 'New', child: const PetalMark())
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The sign beside a row that is pushed aside. It lights up once letting go
/// will mark the message as read.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.past});
  final bool past;

  @override
  Widget build(BuildContext context) {
    final color = past ? context.hues.bloomText : context.hues.inkSoft;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: past ? 1.2 : 1,
          duration: context.motion(Moves.quick),
          child: Icon(Icons.drafts_rounded, size: 24, color: color),
        ),
        const SizedBox(height: 3),
        Text('Read', style: T.tiny.weight(640).tint(color)),
      ],
    );
  }
}

/// The paper behind the words, somewhere between a whole slip and a square.
class _PaperPainter extends CustomPainter {
  _PaperPainter(this.color, this.t, this.line);
  final Color color;
  final double t;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const square = Rect.fromLTWH(13, 13, 44, 44);
    final r = Rect.lerp(square, Offset.zero & size, t)!;
    final sheet = RRect.fromRectAndRadius(Offset.zero & r.size, Radius.circular(5 + 3 * (1 - t)));
    if (t < 1) {
      canvas.drawRect(
        Rect.fromLTRB(69, size.height - 1, size.width, size.height),
        Paint()..color = line.withValues(alpha: line.a * (1 - t)),
      );
    }
    canvas
      ..save()
      ..translate(r.left, r.top)
      ..rotate(math.sin(t * math.pi) * -.03 - .035 * (1 - t))
      ..drawRRect(
        sheet.shift(Offset(0, 1.5 + 4 * t)),
        Paint()
          ..color = const Color(0xFF1C1030).withValues(alpha: .13)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.5 + 6 * t),
      )
      ..drawRRect(sheet, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.t != t || old.color != color || old.line != line;
}
