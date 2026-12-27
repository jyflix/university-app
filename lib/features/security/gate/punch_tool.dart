import 'dart:math' as math;

import '../../../core/core.dart';

/// A pass on the desk with the ticket punch below it. Push the punch up into
/// the paper and it bites. A tap does the same in one go.
class PunchDesk extends StatefulWidget {
  const PunchDesk({
    super.key,
    required this.pass,
    required this.hole,
    required this.onBite,
    required this.hint,
    this.idle = false,
    this.locked = false,
    this.small = false,
    this.onLocked,
    this.label = 'Punch the pass',
  });

  /// The slip on the desk. [hole] says where its next hole goes, counted from
  /// its lower left corner. It is null once there is nothing left to punch.
  final Widget pass;
  final Offset Function(Size slip)? hole;
  final VoidCallback onBite;

  /// The words beside the tool: `Push it into the pass`.
  final String hint;

  /// Whether the tool lies still, because the pass was just punched.
  final bool idle;

  /// Whether the pass is not good. The jaws do not close on it then, and
  /// [onLocked] is called instead of [onBite].
  final bool locked;

  /// Whether the tool has three quarters of its size, for short screens.
  final bool small;
  final VoidCallback? onLocked;
  final String label;

  @override
  State<PunchDesk> createState() => PunchDeskState();
}

/// Public, so that a button elsewhere on the page can [punch] as well.
class PunchDeskState extends State<PunchDesk> with TickerProviderStateMixin {
  /// How far the tool is pushed in, 0 at rest and 1 over the hole.
  late final _push = AnimationController(
    vsync: this,
    upperBound: 1.06,
    duration: const Duration(milliseconds: 260),
  );
  late final _squeeze = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 260),
  );
  bool _busy = false;
  double _way = 80;
  double get _k => widget.small ? .76 : 1;

  @override
  void dispose() {
    _push.dispose();
    _squeeze.dispose();
    super.dispose();
  }

  Future<void> punch() async {
    if (_busy || widget.idle || widget.hole == null) return;
    if (widget.locked) {
      Buzz.thud(context);
      widget.onLocked?.call();
      if (!context.calm) {
        await _push
            .animateTo(.5, duration: const Duration(milliseconds: 130), curve: Curves.easeOut)
            .orCancel
            .catchError((_) {});
      }
      if (mounted) _rest();
      return;
    }
    _busy = true;
    if (context.calm) {
      widget.onBite();
    } else {
      await _push
          .animateTo(
            1,
            duration: Duration(milliseconds: (260 * (1 - _push.value)).round() + 30),
            curve: Curves.easeInCubic,
          )
          .orCancel
          .catchError((_) {});
      if (!mounted) return;
      await _squeeze.forward().orCancel.catchError((_) {});
      if (!mounted) return;
      widget.onBite();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      _squeeze.reverse();
    }
    _busy = false;
    _rest();
  }

  void _rest() => context.calm
      ? _push.value = 0
      : _push.animateTo(0, duration: const Duration(milliseconds: 520), curve: Moves.spring);

  void _move(DragUpdateDetails d) {
    if (_busy || widget.idle) return;
    // A pass that is not good pushes back.
    _push.value = (_push.value - d.delta.dy / _way * (widget.locked ? .4 : 1)).clamp(
      0,
      widget.locked ? .55 : 1.06,
    );
    if (!widget.locked && _push.value > .94) punch();
  }

  @override
  Widget build(BuildContext context) => _Desk(
    slip: widget.pass,
    scale: _k,
    tool: (slip) {
      final hole = widget.hole?.call(slip);
      if (hole == null) return null;
      _way = hole.dy + _rise * _k;
      return AnimatedBuilder(
        animation: Listenable.merge([_push, _squeeze]),
        builder: (context, _) => Transform.translate(
          offset: Offset(0, -_way * _push.value),
          child: Semantics(
            container: true,
            button: true,
            label: widget.label,
            onTap: punch,
            excludeSemantics: true,
            child: EagerDrag(
              onMove: _move,
              onEnd: (v) {
                if (_busy || widget.idle) return;
                if (_push.value < .05 || v.dy < -500) {
                  punch();
                } else {
                  if (widget.locked && _push.value > .3) widget.onLocked?.call();
                  _rest();
                }
              },
              child: CustomPaint(
                size: _toolSize * _k,
                painter: _ToolPainter(
                  _squeeze.value,
                  context.hues.bloom,
                  scale: _k,
                  locked: widget.locked,
                ),
              ),
            ),
          ),
        ),
      );
    },
    hole: widget.hole,
    hint: widget.hint,
  );
}

const _toolSize = Size(92, 124);

/// From the lower edge of the slip to the middle of the jaws at rest.
const _rise = 30.0;

class _Desk extends StatelessWidget {
  const _Desk({
    required this.slip,
    required this.tool,
    required this.hole,
    required this.hint,
    required this.scale,
  });
  final Widget slip;
  final Widget? Function(Size slip) tool;
  final Offset Function(Size slip)? hole;
  final String hint;
  final double scale;

  double get _room => 122 * scale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final at = hole?.call(Size(box.maxWidth, 0));
      final wide = MediaQuery.textScalerOf(context).scale(10) / 10;
      // The words go to whichever side of the tool has more room.
      final right = at == null || at.dx < box.maxWidth / 2 - 10;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              slip,
              Resize(child: SizedBox(height: at == null ? 0 : _room)),
            ],
          ),
          if (at != null) ...[
            Positioned(
              left: right ? at.dx + 48 * scale : 0,
              right: right ? 0 : box.maxWidth - at.dx + 48 * scale,
              bottom: 0,
              height: _room,
              child: Align(
                alignment: const Alignment(-1, .1),
                child: Swap(
                  child: Text(
                    hint,
                    key: ValueKey(hint),
                    maxLines: wide > 1.2 ? 4 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.body.size(16).tint(context.hues.inkSoft),
                  ),
                ),
              ),
            ),
            Positioned(
              left: at.dx - _toolSize.width * scale / 2,
              bottom: _room - (_rise + _toolSize.height - _ToolPainter.jaw) * scale,
              child: tool(Size(box.maxWidth, 0))!,
            ),
          ],
        ],
      );
    },
  );
}

/// A conductor's ticket punch, jaws up, seen from the front.
class _ToolPainter extends CustomPainter {
  _ToolPainter(this.squeeze, this.grip, {required this.scale, required this.locked});
  final double squeeze;
  final Color grip;
  final double scale;
  final bool locked;

  /// The middle of the jaws, from the top of the box.
  static const jaw = 19.0;

  @override
  void paint(Canvas canvas, Size box) {
    canvas.scale(scale);
    const size = _toolSize;
    const steel = Color(0xFFC9D0DA),
        light = Color(0xFFF1F4F8),
        dark = Color(0xFF8A95A5),
        deep = Color(0xFF566070);
    final p = Paint();
    final x = size.width / 2;
    const pivot = 54.0;
    final spread = 1 - squeeze * .62;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, size.height - 6), width: 66 * spread, height: 9),
      p..color = const Color(0xFF1C1030).withValues(alpha: .1),
    );

    // Two handles that swing about the pin.
    for (final s in const [-1.0, 1.0]) {
      final stem = Path()
        ..moveTo(x + s * 2, pivot)
        ..quadraticBezierTo(x + s * 21 * spread, pivot + 14, x + s * 24 * spread, size.height - 14);
      canvas
        ..drawPath(
          stem,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round
            ..color = s < 0 ? steel : dark,
        )
        ..save()
        ..clipRect(Rect.fromLTRB(0, pivot + 21, size.width, size.height))
        ..drawPath(
          stem,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 14
            ..strokeCap = StrokeCap.round
            ..color = s < 0 ? grip : Color.lerp(grip, const Color(0xFF120C20), .24)!,
        )
        ..restore();
    }
    // The head: a steel block with the die in it.
    final head = RRect.fromLTRBAndCorners(
      x - 18,
      2,
      x + 18,
      pivot - 6,
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: const Radius.circular(9),
      bottomRight: const Radius.circular(9),
    );
    canvas
      ..drawRRect(
        head.shift(const Offset(0, 3)),
        p..color = const Color(0xFF1C1030).withValues(alpha: .18),
      )
      ..drawRRect(head, p..color = steel)
      ..save()
      ..clipRRect(head)
      ..drawRect(Rect.fromLTRB(x + 5, 0, x + 20, pivot), p..color = dark)
      ..drawRect(Rect.fromLTRB(x - 18, 0, x - 12, pivot), p..color = light)
      ..restore()
      ..drawCircle(Offset(x, jaw), 12, p..color = deep)
      ..drawCircle(
        Offset(x, jaw),
        9.5 - squeeze * 2.5,
        p..color = locked ? const Color(0xFFDB3515) : const Color(0xFF2C3340),
      )
      ..drawArc(
        Rect.fromCircle(center: const Offset(0, jaw).translate(x, 0), radius: 11),
        math.pi * .8,
        math.pi * .7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = light,
      )
      ..drawCircle(Offset(x, pivot - 1), 8.5, p..color = deep)
      ..drawCircle(Offset(x - 1, pivot - 2), 5, p..color = steel);
  }

  @override
  bool shouldRepaint(_ToolPainter old) =>
      old.squeeze != squeeze || old.grip != grip || old.scale != scale || old.locked != locked;
}
