import 'dart:math' as math;

import '../../../core/core.dart';
import 'cabinet.dart';
import 'part_art.dart';

/// A drawer pulled out, seen from above, with as many parts in it as there are
/// in the store. [pull] says how far it has come out from under the cabinet,
/// 0 to 1.
class OpenDrawer extends StatefulWidget {
  const OpenDrawer({
    super.key,
    required this.part,
    required this.count,
    required this.pull,
    required this.onPull,
    required this.onDrop,
  });
  final String part;
  final int count;
  final Animation<double> pull;

  /// Called while a finger moves the drawer, with the pixels it moved, and when
  /// it lets go, with its speed in pixels per second.
  final ValueChanged<double> onPull, onDrop;

  /// How deep a drawer is, in pixels.
  static const depth = 218.0;

  @override
  State<OpenDrawer> createState() => _OpenDrawerState();
}

class _OpenDrawerState extends State<OpenDrawer> with SingleTickerProviderStateMixin {
  /// The number of parts drawn. It runs after the real count, so that parts
  /// land one by one.
  late final _shown = AnimationController.unbounded(vsync: this, value: widget.count.toDouble());

  @override
  void didUpdateWidget(OpenDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.part != widget.part || context.calm) {
      _shown.value = widget.count.toDouble();
    } else if (oldWidget.count != widget.count) {
      _shown.animateTo(
        widget.count.toDouble(),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    return Semantics(
      label: '${widget.part}, ${widget.count} in the drawer',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) => widget.onPull(d.delta.dy),
        onVerticalDragEnd: (d) => widget.onDrop(d.primaryVelocity ?? 0),
        onVerticalDragCancel: () => widget.onDrop(0),
        child: AnimatedBuilder(
          animation: widget.pull,
          child: SizedBox(
            height: OpenDrawer.depth,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _DrawerPainter(PartLook.of(widget.part), light, _shown),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 21,
                  child: Center(
                    child: ExcludeSemantics(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: light.on(const Color(0xFFFFF4E2)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          widget.part,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.printed.size(15).weight(720).tint(Hues.slipInk),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // It slides out from under the cabinet, front first.
          builder: (context, drawer) {
            final out = OpenDrawer.depth * widget.pull.value.clamp(0.0, 1.1);
            return SizedBox(
              height: out,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.bottomCenter,
                  minHeight: OpenDrawer.depth,
                  maxHeight: OpenDrawer.depth,
                  child: drawer,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DrawerPainter extends CustomPainter {
  _DrawerPainter(this.look, this.light, this.shown) : super(repaint: shown);
  final PartLook look;
  final IndoorLight light;
  final Animation<double> shown;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    Color on(int argb) => light.on(Color(argb));
    final tray = Rect.fromLTRB(10, 0, size.width - 10, size.height - 16);
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          tray.translate(0, 10),
          bottomLeft: const Radius.circular(14),
          bottomRight: const Radius.circular(14),
        ),
        p..color = const Color(0xFF1B1440).withValues(alpha: .2),
      )
      ..drawRect(
        Rect.fromLTRB(tray.left, 0, tray.right, tray.bottom - 20),
        p..color = on(0xFF6E8627),
      )
      ..drawRect(
        Rect.fromLTRB(tray.left + 9, 0, tray.right - 9, tray.bottom - 48),
        p..color = light.on(drawerPaper),
      )
      // The shade of the cabinet falls into it.
      ..drawRect(
        Rect.fromLTRB(tray.left + 9, 0, tray.right - 9, 26),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFF1B1440).withValues(alpha: .42), const Color(0x001B1440)],
          ).createShader(Rect.fromLTRB(0, 0, size.width, 26)),
      )
      // The front.
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          tray.left - 5,
          tray.bottom - 48,
          tray.right + 5,
          tray.bottom,
          bottomLeft: const Radius.circular(12),
          bottomRight: const Radius.circular(12),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        p..color = on(0xFF8AA834),
      )
      ..drawRect(
        Rect.fromLTRB(tray.left - 5, tray.bottom - 48, tray.right + 5, tray.bottom - 42),
        p..color = on(0xFFA9C653),
      );
    final inside = Rect.fromLTRB(tray.left + 18, 14, tray.right - 18, tray.bottom - 56);
    final count = shown.value;
    final scale = _fit(look, math.max(1, count.ceil()), inside.size);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(tray.left + 9, 0, tray.right - 9, tray.bottom - 48));
    for (final (i, item) in layParts(look, count.ceil(), inside.size, scale).indexed) {
      // The last part may still be falling into the drawer.
      final there = (count - i).clamp(0.0, 1.0);
      paintPart(
        canvas,
        look,
        inside.topLeft + item.at - Offset(0, 40 * (1 - there)),
        light,
        scale: scale * (.5 + .5 * there),
        turn: item.turn + (1 - there) * .8,
      );
    }
    canvas.restore();
    if (count.round() <= 0) {
      p.color = on(0xFFD9BE8C);
      for (var i = 0; i < 9; i++) {
        canvas.drawCircle(
          Offset(
            inside.left + inside.width * ((i * .37 + .1) % 1),
            inside.top + inside.height * ((i * .23 + .2) % 1),
          ),
          1.6 + i % 3 * .6,
          p,
        );
      }
    }
  }

  /// The scale at which [count] parts fit into [room], large when there are
  /// few.
  static double _fit(PartLook look, int count, Size room) {
    for (final s in const [1.5, 1.35, 1.2, 1.05, .92, .8, .7, .6]) {
      if ((room.width / (look.size.width * s + 5)).floor() *
              (room.height / (look.size.height * s + 5)).floor() >=
          count) {
        return s;
      }
    }
    return .52;
  }

  @override
  bool shouldRepaint(_DrawerPainter old) => old.look != look || old.light != light;
}

/// Says in a few words whether [count] of a part is enough.
String stockWord(int count) =>
    count == 0 ? 'Empty' : (count <= lowMark ? 'Running low' : 'Enough for now');
