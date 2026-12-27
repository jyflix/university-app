import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
import '../shelves/shelf_flow.dart';
import '../shelves/spine_view.dart';

/// Pretends to scan the spine of a book, and says so: the camera stays off. You
/// touch the book you mean, the light runs along the shelves and stops there,
/// and the page closes with that [Book] as its result.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(vsync: this);
  Standing? _found;
  bool _read = false;

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  Future<void> _pick(Standing s, double width) async {
    if (_found != null) return;
    Buzz.tick(context);
    setState(() => _found = s);
    if (!context.calm) {
      // The light runs shelf after shelf, always at the same speed.
      _sweep.duration = Duration(
        milliseconds: (380 + 900 * (s.row + s.box.center.dx / width)).round(),
      );
      await _sweep.forward().orCancel.catchError((_) {});
    }
    if (!mounted) return;
    Buzz.thud(context);
    setState(() => _read = true);
    await Future<void>.delayed(const Duration(milliseconds: 620));
    if (mounted) Navigator.pop(context, s.book);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final light = LibraryLight(12, dark: context.hues.dark);
    final time = Ambient.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.15);
    return CampusPage(
      title: 'Scan the spine',
      lead: 'The camera stays off here. Touch the book you are holding.',
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(top: 8),
          sliver: SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (context, box) {
                final flow = ShelfFlow(library, library.books, width: box.maxWidth, scale: scale);
                final goal = _found;
                return SizedBox(
                  height: flow.height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: CasePainter(
                            flow,
                            light,
                            (b) => library.available(b.id),
                            scale: scale,
                          ),
                        ),
                      ),
                      for (final s in flow.spots)
                        if (!s.isCard)
                          Positioned.fromRect(
                            rect: s.box,
                            child: Press(
                              onTap: () => unawaited(_pick(s, box.maxWidth)),
                              give: .95,
                              label: s.book.title,
                              child: AnimatedSlide(
                                duration: context.motion(Moves.brisk),
                                curve: Moves.bouncy,
                                offset: Offset(0, _read && goal!.book.id == s.book.id ? -.08 : 0),
                                child: SpineView(s.book, s.box.size, light: light),
                              ),
                            ),
                          ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _BeamPainter(flow, _sweep, time, goal, _read),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 18, Gap.page, 0),
            child: Swap(
              child: Text(
                _read
                    ? '${_found!.book.shelf}, ${_found!.book.title}'
                    : (_found == null
                          ? 'Books whose copies are all out are not here to scan.'
                          : 'Reading'),
                key: ValueKey((_found == null, _read)),
                style: T.body.size(16.5).tint(context.hues.inkSoft),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The line of light. It idles over the first shelf, runs to the book that was
/// touched, and rests on it.
class _BeamPainter extends CustomPainter {
  _BeamPainter(this.flow, this.sweep, this.time, this.goal, this.read)
    : super(repaint: Listenable.merge([sweep, time]));
  final ShelfFlow flow;
  final Animation<double> sweep;
  final ValueNotifier<double> time;
  final Standing? goal;
  final bool read;

  static const _red = Color(0xFFFF4A3D);

  @override
  void paint(Canvas canvas, Size size) {
    final goal = this.goal;
    var row = 0;
    var x = size.width * (.5 - .42 * math.cos(time.value * .9));
    if (goal != null) {
      final way = read
          ? goal.row + goal.box.center.dx / size.width
          : sweep.value * (goal.row + goal.box.center.dx / size.width);
      row = way.floor();
      x = (way - row) * size.width;
    }
    final top = row * flow.pitch + 8, foot = top + flow.tall + ShelfFlow.top - 8;
    if (read && goal != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          goal.box.translate(0, -goal.box.height * .08).inflate(4),
          const Radius.circular(5),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFF4E2),
      );
      return;
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(x - 11, top, x + 11, foot),
        Paint()..color = _red.withValues(alpha: .2),
      )
      ..drawRect(Rect.fromLTRB(x - 1.5, top, x + 1.5, foot), Paint()..color = _red)
      ..drawRect(
        Rect.fromLTRB(x - 14, foot, x + 14, foot + 3),
        Paint()..color = _red.withValues(alpha: .75),
      );
  }

  @override
  bool shouldRepaint(_BeamPainter old) => old.goal != goal || old.read != read || old.flow != flow;
}
