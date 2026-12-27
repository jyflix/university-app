import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'part_art.dart';

/// With this many left or fewer, a part counts as running low.
const lowMark = 3;

/// The workshop wall: tools on their hooks behind the headline, and below them
/// the drawers. Pull one towards you, or tap it.
class Cabinet extends StatelessWidget {
  const Cabinet({
    super.key,
    required this.parts,
    required this.clear,
    required this.open,
    required this.pull,
    required this.onPull,
    required this.onDrop,
    required this.onTap,
  });
  final Map<String, int> parts;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// The part whose drawer is out, or null. [pull] says how far it is out, 0 to
  /// 1.
  final String? open;
  final Animation<double> pull;

  /// Called while a finger pulls the drawer of [part], with the pixels it
  /// moved. [onDrop] follows when it lets go, with its speed in pixels per
  /// second.
  final void Function(String part, double by) onPull;
  final ValueChanged<double> onDrop;
  final ValueChanged<String> onTap;

  /// Where the drawer of each part goes, four to a row. A tube is long and gets
  /// two places.
  static List<({String part, int column, int row, int span})> places(Iterable<String> parts) {
    final out = <({String part, int column, int row, int span})>[];
    var column = 0, row = 0;
    for (final p in parts) {
      final span = PartLook.of(p) == PartLook.tube ? 2 : 1;
      if (column + span > 4) {
        column = 0;
        row++;
      }
      out.add((part: p, column: column, row: row, span: span));
      column += span;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final all = places(parts.keys);
        final rows = all.isEmpty ? 1 : all.last.row + 1;
        final frame = Rect.fromLTRB(10, clear + 20, size.width - 10, size.height + 4);
        final w = (frame.width - 14) / 4, h = (frame.height - 13) / math.max(2, rows);
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: _WallPainter(light, frame))),
            for (final d in all)
              Positioned(
                left: frame.left + 7 + d.column * w,
                top: frame.top + 9 + d.row * h,
                width: w * d.span,
                height: h,
                child: _Front(
                  part: d.part,
                  count: parts[d.part]!,
                  light: light,
                  pull: open == d.part ? pull : null,
                  onPull: (by) => onPull(d.part, by),
                  onDrop: onDrop,
                  onTap: () => onTap(d.part),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WallPainter extends CustomPainter {
  _WallPainter(this.light, this.frame);
  final IndoorLight light;
  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFE9B98A)));
    // Pegboard.
    p.color = light.wall(const Color(0xFFC98F5E));
    for (var y = 14.0; y < frame.top; y += 17) {
      for (var x = 11.0; x < size.width; x += 17) {
        canvas.drawCircle(Offset(x, y), 1.7, p);
      }
    }
    _tools(canvas, size);
    // The cabinet, with a lamp over it at night.
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          frame.translate(0, 8),
          topLeft: const Radius.circular(12),
          topRight: const Radius.circular(12),
        ),
        p..color = const Color(0xFF1B1440).withValues(alpha: .22),
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          frame,
          topLeft: const Radius.circular(10),
          topRight: const Radius.circular(10),
        ),
        p..color = light.on(const Color(0xFF41511A)),
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          frame.left - 4,
          frame.top - 5,
          frame.right + 4,
          frame.top + 4,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
          bottomLeft: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        ),
        p..color = light.on(const Color(0xFF7D9A2C)),
      );
    if (light.night) {
      final c = Offset(size.width / 2, frame.top - 20);
      canvas.drawCircle(
        c,
        size.width * .8,
        Paint()
          ..shader = ui.Gradient.radial(c, size.width * .8, [
            const Color(0x3DFFD98A),
            const Color(0x00FFD98A),
          ]),
      );
    }
  }

  /// Hung up to the right, where the headline seldom reaches.
  void _tools(Canvas canvas, Size size) {
    final p = Paint();
    Color on(int argb) => light.night
        ? light.wall(Color(argb))
        : Color.lerp(Color(argb), const Color(0xFFE9B98A), .3)!;
    // A saw at the top, and a hammer at the right edge if the screen is wide
    // enough.
    final x = size.width * .5;
    canvas
      ..save()
      ..translate(x - 40, 58)
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(84, 8)
          ..lineTo(84, 18)
          ..lineTo(0, 27)
          ..close(),
        p..color = on(0xFFD5DCE3),
      )
      ..drawRRect(
        RRect.fromLTRBR(-26, -4, 4, 31, const Radius.circular(8)),
        p..color = on(0xFFB4552A),
      )
      ..drawRRect(
        RRect.fromLTRBR(-19, 6, -5, 21, const Radius.circular(6)),
        p..color = light.wall(const Color(0xFFE9B98A)),
      )
      ..restore();
    if (size.width < 380) return;
    canvas
      ..save()
      ..translate(size.width - 54, 112)
      ..drawRRect(
        RRect.fromLTRBR(-4, 4, 4, 62, const Radius.circular(4)),
        p..color = on(0xFFB4552A),
      )
      ..drawRRect(
        RRect.fromLTRBR(-20, -7, 14, 8, const Radius.circular(3)),
        p..color = on(0xFF6D7885),
      )
      ..drawPath(
        Path()
          ..moveTo(14, -6)
          ..lineTo(27, 3)
          ..lineTo(14, 7)
          ..close(),
        p,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_WallPainter old) => old.light != light || old.frame != frame;
}

/// The front of one drawer: a window with the part behind it, the label, and
/// the handle. While the drawer is out, there is a dark hole in its place.
class _Front extends StatelessWidget {
  const _Front({
    required this.part,
    required this.count,
    required this.light,
    required this.pull,
    required this.onPull,
    required this.onDrop,
    required this.onTap,
  });
  final String part;
  final int count;
  final IndoorLight light;
  final Animation<double>? pull;
  final ValueChanged<double> onPull;
  final ValueChanged<double> onDrop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final low = count <= lowMark;
    return RawGestureDetector(
      gestures: {
        PullDown: GestureRecognizerFactoryWithHandlers<PullDown>(PullDown.new, (pull) {
          pull
            ..onUpdate = ((d) => onPull(d.delta.dy))
            ..onEnd = ((d) => onDrop(d.primaryVelocity ?? 0))
            ..onCancel = (() => onDrop(0));
        }),
      },
      child: Press(
        onTap: onTap,
        give: .97,
        selected: pull != null,
        label: '$part, $count in the drawer${low ? ', running low' : ''}',
        child: AnimatedBuilder(
          animation: pull ?? kAlwaysDismissedAnimation,
          builder: (context, _) => CustomPaint(
            painter: _FrontPainter(PartLook.of(part), light, low, pull?.value ?? 0),
            child: Opacity(
              opacity: 1 - ((pull?.value ?? 0) * 5).clamp(0.0, 1.0),
              child: MediaQuery.withNoTextScaling(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final r = _plate(box.biggest).deflate(1);
                    return Stack(
                      children: [
                        Positioned.fromRect(
                          rect: r,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: r.width - 2),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    part,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: T
                                        .style(12, 620, width: 86, height: 1.02)
                                        .tint(Hues.slipInk),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    '$count',
                                    style: T.figure
                                        .size(18)
                                        .tint(low ? Hues.stampRed : Hues.slipInk),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the label sits on a drawer of [size].
Rect _plate(Size size) => Rect.fromLTRB(10, size.height * .44, size.width - 10, size.height * .84);

class _FrontPainter extends CustomPainter {
  _FrontPainter(this.look, this.light, this.low, this.out);
  final PartLook look;
  final IndoorLight light;
  final bool low;
  final double out;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final box = RRect.fromRectAndRadius((Offset.zero & size).deflate(3), const Radius.circular(7));
    canvas.drawRRect(box, p..color = light.on(const Color(0xFF1F2709)));
    final gone = (out * 5).clamp(0.0, 1.0);
    if (gone >= 1) return;
    // It comes towards you: larger, and with a shadow, before it leaves.
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(1 + gone * .12)
      ..translate(-size.width / 2, -size.height / 2);
    if (gone > 0) canvas.saveLayer(null, p..color = Colors.white.withValues(alpha: 1 - gone));
    final r = box.outerRect;
    canvas
      ..drawRRect(box, p..color = light.on(const Color(0xFF8AA834)))
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          r.left,
          r.top,
          r.right,
          r.top + 5,
          topLeft: const Radius.circular(7),
          topRight: const Radius.circular(7),
        ),
        p..color = light.on(const Color(0xFFA9C653)),
      );
    // A window with one part behind it.
    final pane = Rect.fromLTRB(r.left + 9, r.top + 10, r.right - 9, _plate(size).top - 4);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(pane, const Radius.circular(5)),
        p..color = light.on(const Color(0xFF55691C)),
      )
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(pane, const Radius.circular(5)));
    final s = math
        .min(pane.height * .9 / look.size.height, pane.width * .86 / look.size.width)
        .clamp(.3, 1.0);
    paintPart(canvas, look, pane.center, light, scale: s);
    canvas
      ..restore()
      // The label.
      ..drawRRect(
        RRect.fromRectAndRadius(_plate(size), const Radius.circular(3)),
        p..color = light.on(const Color(0xFFFFF4E2)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(r.center.dx, r.bottom - r.height * .09),
            width: 30,
            height: 6,
          ),
          const Radius.circular(3),
        ),
        p..color = light.on(const Color(0xFFE7ECF0)),
      );
    if (low) {
      final c = Offset(r.right - 11, r.top + 10);
      canvas
        ..drawCircle(c, 9.5, p..color = light.on(const Color(0xFFFFF4E2)))
        ..drawCircle(c, 8, p..color = const Color(0xFFC03A1C))
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c - const Offset(0, 1.6), width: 2.4, height: 6.4),
            const Radius.circular(1.2),
          ),
          p..color = Colors.white,
        )
        ..drawCircle(c + const Offset(0, 3.9), 1.4, p);
    }
    if (gone > 0) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FrontPainter old) =>
      old.look != look || old.light != light || old.low != low || old.out != out;
}
