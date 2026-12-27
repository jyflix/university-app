import 'dart:math' as math;

import '../../../core/core.dart';
import 'callers.dart';

/// A make-believe scanner that never turns the camera on. In its viewfinder the
/// [callers] hold up their phones one after the other: swipe to the right one
/// and read it.
class ScanView extends StatefulWidget {
  const ScanView({super.key, required this.callers, required this.onRead});
  final List<Caller> callers;
  final ValueChanged<AppLink> onRead;

  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView> with SingleTickerProviderStateMixin {
  final _pages = PageController();
  late final _lock = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    _lock.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (_lock.value > 0) return;
    if (!context.calm) await _lock.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    Buzz.thud(context);
    widget.onRead(widget.callers[_at].link);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    if (widget.callers.isEmpty) {
      return const EmptyState(
        title: 'No pass in sight',
        line: 'Nobody has a pass that could be scanned now. New ones come from the hostel and from hosts.',
      );
    }
    final at = widget.callers[_at];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(30),
          child: SizedBox(
            height: math.min(400, MediaQuery.sizeOf(context).height * .45),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pages,
                  itemCount: widget.callers.length,
                  onPageChanged: (i) {
                    Buzz.tick(context);
                    setState(() => _at = i);
                  },
                  itemBuilder: (context, i) => _Held(widget.callers[i]),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _FinderPainter(_lock, Ambient.of(context), still: context.calm),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(at.name, style: T.heading),
                  Text(
                    '${at.paper == Paper.canary ? 'Outpass' : 'Visitor pass'}, ${Fmt.time(at.due)}',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
              ),
            ),
            if (widget.callers.length > 1) ...[
              RoundButton(
                Icons.chevron_left_rounded,
                label: 'The one before',
                onTap: _at == 0 ? null : () => _turn(-1),
              ),
              const SizedBox(width: 8),
              RoundButton(
                Icons.chevron_right_rounded,
                label: 'The next one',
                onTap: _at == widget.callers.length - 1 ? null : () => _turn(1),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        CampusButton('Read this one', icon: Icons.center_focus_strong_rounded, onTap: _read),
        const SizedBox(height: 12),
        Text(
          'The camera stays off here. These are the passes that could be held up at the gate now.',
          style: T.small.tint(h.inkSoft),
        ),
      ],
    );
  }

  void _turn(int by) => _pages.animateToPage(
    _at + by,
    duration: context.motion(Moves.brisk) + const Duration(milliseconds: 1),
    curve: Moves.ease,
  );
}

/// Somebody holding their phone up to the camera.
class _Held extends StatelessWidget {
  const _Held(this.caller);
  final Caller caller;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = math.min(box.maxWidth * .5, box.maxHeight * .5);
      return ColoredBox(
        color: Color.lerp(
          FaceAvatar.backs[caller.seed % FaceAvatar.backs.length],
          const Color(0xFF2A2440),
          .42,
        )!,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: -box.maxHeight * .04,
              child: LivePaint(of: caller.key, size: Size.square(box.maxHeight * .82), (
                canvas,
                size,
                t,
              ) {
                canvas
                  ..translate(0, math.sin(t * .8) * 2)
                  ..scale(size.width / 100);
                paintFace(canvas, caller.face);
                // The rest of the shirt, down to the edge of the picture.
                final cloth = wearOf(caller.face);
                canvas
                  ..drawRect(const Rect.fromLTRB(6.6, 99, 50.5, 140), Paint()..color = cloth)
                  ..drawRect(
                    const Rect.fromLTRB(50, 99, 93.4, 140),
                    Paint()..color = Color.lerp(cloth, const Color(0xFF1C1726), .2)!,
                  );
              }),
            ),
            Align(
              alignment: const Alignment(0, .92),
              child: Transform.rotate(
                angle: caller.seed.isEven ? -.05 : .04,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: wide + 26,
                      height: wide + 62,
                      decoration: ShapeDecoration(
                        color: const Color(0xFF17131F),
                        shape: Corners.soft(24),
                      ),
                      padding: const EdgeInsets.all(7),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: caller.paper.day,
                          shape: Corners.soft(18),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CodeSquare('${caller.link}', size: wide - 14),
                            const SizedBox(height: 7),
                            Text(
                              caller.short,
                              style: T.label.size(13).tint(Hues.slipInk),
                              textScaler: TextScaler.noScaling,
                            ),
                          ],
                        ),
                      ),
                    ),
                    // The fingers around the edge.
                    for (var i = 0; i < 4; i++)
                      Positioned(
                        right: -9,
                        bottom: 18.0 + i * 21,
                        child: Container(
                          width: 24,
                          height: 17,
                          decoration: BoxDecoration(
                            color: skinOf(caller.face),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    Positioned(
                      left: -8,
                      bottom: 40,
                      child: Transform.rotate(
                        angle: .3,
                        child: Container(
                          width: 22,
                          height: 52,
                          decoration: BoxDecoration(
                            color: skinOf(caller.face),
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Four corners that close in on the code, and the red line that looks for it.
class _FinderPainter extends CustomPainter {
  _FinderPainter(this.locked, this.clock, {required this.still})
    : super(repaint: Listenable.merge([locked, clock]));
  final Animation<double> locked;
  final ValueNotifier<double> clock;

  /// Whether the red line stays in one place instead of moving up and down.
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final lock = locked.value, time = still ? .3 : clock.value;
    final t = Moves.spring.transform(lock);
    final far = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width - 44,
      height: size.height - 44,
    );
    final code = math.min(size.width, size.height) * .5;
    final near = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .655),
      width: code + 8,
      height: code + 8,
    );
    final r = Rect.lerp(far, near, t)!;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(const Color(0xFFFFFFFF), const Color(0xFF7CF0A8), lock)!;
    const arm = 26.0, bend = 12.0;
    for (final (x, y, sx, sy) in [
      (r.left, r.top, 1.0, 1.0),
      (r.right, r.top, -1.0, 1.0),
      (r.right, r.bottom, -1.0, -1.0),
      (r.left, r.bottom, 1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + sy * arm)
          ..lineTo(x, y + sy * bend)
          ..quadraticBezierTo(x, y, x + sx * bend, y)
          ..lineTo(x + sx * arm, y),
        line,
      );
    }
    if (lock > 0) return;
    final y = r.top + r.height * (.5 + .44 * math.sin(time * 1.5));
    canvas.drawRRect(
      RRect.fromLTRBR(r.left + 14, y - 1.5, r.right - 14, y + 1.5, const Radius.circular(2)),
      Paint()..color = const Color(0xFFFF5A3C).withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(_FinderPainter old) => old.still != still;
}
