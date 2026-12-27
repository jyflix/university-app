import '../../../core/core.dart';
import 'bench.dart';
import 'door_painter.dart';
import 'front_painter.dart';
import 'room_motion.dart';
import 'room_plan.dart';
import 'token_paper.dart';
import 'veranda_painter.dart';
import 'walkers.dart';

/// Room 1 from the doctor's chair. Slide the door open and the next person on
/// the bench gets up, walks in and sits down across the desk.
class RoomScene extends StatefulWidget {
  const RoomScene({super.key, required this.clear, required this.onNote, required this.onShelf});

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// Called when the note pad on the desk is touched, or what the patient says.
  final VoidCallback onNote;

  /// Called when the jar on the desk is touched. It opens the medicine shelf.
  final VoidCallback onShelf;

  @override
  State<RoomScene> createState() => _RoomSceneState();
}

class _RoomSceneState extends State<RoomScene> with SingleTickerProviderStateMixin {
  late final _motion = RoomMotion(
    this,
    onShut: () => mounted ? Buzz.thud(context) : null,
    onAway: () => _bench.currentState?.moveUp(),
  );
  final _bench = GlobalKey<BenchState>();
  final _papers = TokenBox();
  Pulse? _pulse;
  RoomPlan? _plan;
  String? _inside;
  double _woken = -100;

  /// Whether the current pull at the door has already called somebody in.
  bool _called = false;

  /// Whether the arrows on the door show. They go once it has been moved.
  bool _hint = true;

  @override
  void initState() {
    super.initState();
    final campus = context.campus;
    if (campus.health.inRoom case final v?) {
      _inside = v.id;
      _motion.seat(Walker(campus.people.byId(v.personId).face, .5));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final health = context.watch<HealthStore>();
    final time = Ambient.of(context);
    (_pulse ??= Pulse(time))
      ..time = time
      ..pace = (52 + 14 * health.queue.length.clamp(0, 7)) / 60;
    final now = health.inRoom;
    if (now?.id == _inside) return;
    _inside = now?.id;
    final calm = context.calm;
    afterFrame(this, () {
      final next = now == null
          ? null
          : Walker(
              context.campus.people.byId(now.personId).face,
              _bench.currentState?.placeOf(now.id) ?? .5,
              held: _papers.of(now.token, next: true),
            );
      _motion.change(next, out: _plan?.away ?? 0, calm: calm);
    });
  }

  @override
  void dispose() {
    _motion.dispose();
    _pulse?.dispose();
    _papers.dispose();
    super.dispose();
  }

  void _grab() {
    _called = false;
    _motion.grab();
  }

  void _pull(DragUpdateDetails d) {
    if (_called) return;
    final plan = _plan!, health = context.campus.health;
    _motion.pull(
      (d.localPosition.dx < plan.opening.center.dx ? -d.delta.dx : d.delta.dx) / plan.leaf,
    );
    if (_hint) setState(() => _hint = false);
    if (_inside == null && health.queue.isNotEmpty && _motion.open >= RoomMotion.enough) {
      // The leaves run the rest of the way by themselves.
      _called = true;
      Buzz.thud(context);
      _motion.letGo(calm: context.calm, push: true);
      health.callNext();
    }
  }

  void _drop([Object? _]) => _motion.letGo(calm: context.calm);

  void _stroke() {
    Buzz.tick(context);
    setState(() => _woken = Ambient.of(context).value);
  }

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final now = context.watchNow(), hour = now.hour + now.minute / 60;
    final light = IndoorLight.of(context), tone = SkyTone.at(hour, dim: light.night ? .22 : 0);
    // The lamp on the veranda lights the people at night, so that their faces
    // can be seen.
    final lit = tone.night > 0 ? SkyTone.lerp(tone, SkyTone.at(17), .5 * tone.night) : tone;
    final time = Ambient.of(context);
    final queue = health.queue, inside = health.inRoom;
    return LayoutBuilder(
      builder: (context, box) {
        final plan = _plan = RoomPlan(box.biggest, clear: widget.clear);
        Widget layer(CustomPainter painter) => Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(child: CustomPaint(painter: painter)),
          ),
        );
        Widget touch(Rect at, String label, VoidCallback onTap) {
          final reach = Rect.fromCenter(
            center: at.center,
            width: at.width < 46 ? 46 : at.width,
            height: at.height < 46 ? 46 : at.height,
          );
          return Positioned.fromRect(
            rect: reach,
            child: Press.builder(
              onTap: onTap,
              label: label,
              builder: (context, pressed) => SizedBox.expand(
                child: pressed == 0
                    ? null
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E2).withValues(alpha: .4 * pressed),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
              ),
            ),
          );
        }

        return Stack(
          children: [
            layer(VerandaPainter(plan, tone, hour, time)),
            Positioned.fill(
              child: Bench(
                key: _bench,
                plan: plan,
                tone: lit,
                queue: queue,
                papers: _papers,
                now: now,
                called: inside?.id,
              ),
            ),
            layer(VerandaWalkPainter(plan, lit, _motion, time)),
            layer(PorchPainter(plan, lit, time, woken: _woken)),
            layer(DoorPainter(plan, light, tone, _motion, taken: inside != null)),
            layer(PulsePainter(plan, light, _pulse!)),
            Positioned.fromRect(
              rect: plan.opening,
              child: Semantics(
                label: inside == null
                    ? (queue.isEmpty ? 'The door, ajar. Nobody is waiting.' : 'The door, ajar')
                    : 'The door, shut',
                onTapHint: 'Call the next person in',
                onTap: inside == null && queue.isNotEmpty ? health.callNext : null,
                child: _DoorDrag(
                  onDown: _grab,
                  onMove: (d) => _pull(
                    DragUpdateDetails(
                      globalPosition: d.globalPosition,
                      delta: d.delta,
                      localPosition: d.localPosition + plan.opening.topLeft,
                    ),
                  ),
                  onEnd: _drop,
                ),
              ),
            ),
            touch(
              Rect.fromCenter(center: plan.cat + const Offset(0, -14), width: 48, height: 40),
              'The cat',
              _stroke,
            ),
            layer(ChairPainter(plan, light, _motion, time)),
            if (_hint && inside == null && queue.isNotEmpty && !context.calm) _Arrows(plan),
            if (inside != null) _Says(plan, _motion, inside, light, onTap: widget.onNote),
            layer(DeskPainter(plan, light, jar: (health.shelf['Lozenges'] ?? 0) / 40)),
            touch(plan.jar, 'The jar. Open the medicine shelf', widget.onShelf),
            if (inside != null) touch(plan.pad, 'The note pad. Write the note', widget.onNote),
            Positioned(
              right: plan.size.width - plan.opening.right + 10,
              top: plan.rail + 2,
              child: IgnorePointer(
                child: Swap(
                  up: -8,
                  alignment: Alignment.topRight,
                  child: inside == null && queue.length > RoomPlan.seats
                      ? _Sign(
                          '${queue.length - RoomPlan.seats} more standing',
                          light,
                          key: ValueKey(queue.length),
                        )
                      : const SizedBox(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A paper sign that hangs from the rail. It says how many more are standing
/// because the bench is full.
class _Sign extends StatelessWidget {
  const _Sign(this.text, this.light, {super.key});
  final String text;
  final IndoorLight light;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SignPainter(light),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 9.5, 9, 3),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: T.style(12, 660, width: 94, height: 1.15).tint(Hues.slipInk),
      ),
    ),
  );
}

class _SignPainter extends CustomPainter {
  _SignPainter(this.light);
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final board = RRect.fromLTRBR(0, 7, size.width, size.height, const Radius.circular(3.5));
    final string = Paint()
      ..color = light.on(const Color(0xFF8A5A2B))
      ..strokeWidth = 1.4;
    canvas
      ..drawLine(const Offset(12, 0), const Offset(12, 8), string)
      ..drawLine(Offset(size.width - 12, 0), Offset(size.width - 12, 8), string)
      ..drawRRect(board.shift(const Offset(0, 2)), Paint()..color = const Color(0x40241C30))
      ..drawRRect(board, Paint()..color = light.on(const Color(0xFFFFF4E2)));
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.light != light;
}

/// Sideways pulls move the door. Everything else goes through to the page and
/// to the people behind.
class _DoorDrag extends StatelessWidget {
  const _DoorDrag({required this.onDown, required this.onMove, required this.onEnd});
  final VoidCallback onDown;
  final GestureDragUpdateCallback onMove;
  final ValueChanged<Object?> onEnd;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    onHorizontalDragStart: (_) => onDown(),
    onHorizontalDragUpdate: onMove,
    onHorizontalDragEnd: onEnd,
    onHorizontalDragCancel: () => onEnd(null),
  );
}

/// Two arrows beside the gap in the door that show how to pull it open.
class _Arrows extends StatelessWidget {
  const _Arrows(this.plan);
  final RoomPlan plan;

  @override
  Widget build(BuildContext context) {
    final o = plan.opening;
    double wave(double time) => (time * .7) % 1.7;
    double go(double time) => Curves.easeOut.transform(wave(time).clamp(0, 1));
    return Positioned(
      left: o.left,
      right: plan.size.width - o.right,
      top: o.top + o.height * .5 - 13,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final right in const [false, true]) ...[
                if (right) SizedBox(width: plan.leaf * RoomMotion.rest * 2 + 26),
                Sway(
                  slide: (t) => Offset((right ? 7 : -7) * go(t), 0),
                  fade: (t) => wave(t) < 1 ? 1 - .7 * go(t) : .3 + (wave(t) - 1).clamp(0, .7),
                  child: Icon(
                    right ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
                    size: 26,
                    color: const Color(0xFFFFF4E2),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The speech bubble of the patient across the desk: why they came.
class _Says extends StatelessWidget {
  const _Says(this.plan, this.motion, this.visit, this.light, {required this.onTap});
  final RoomPlan plan;
  final RoomMotion motion;
  final Visit visit;
  final IndoorLight light;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final left = plan.seat.dx + plan.near * .27;
    final paper = light.on(const Color(0xFFFFFBF2));
    return Positioned(
      left: left,
      right: 18,
      top: plan.opening.top + (plan.small ? 6 : 16),
      child: ListenableBuilder(
        listenable: motion,
        builder: (context, child) {
          final t = (motion.guest?.sit ?? 0) >= 1 ? 1.0 : 0.0;
          return AnimatedScale(
            scale: t == 1 ? 1 : .6,
            alignment: Alignment.bottomLeft,
            duration: context.motion(Moves.brisk),
            curve: Moves.spring,
            child: AnimatedOpacity(
              opacity: t,
              duration: context.motion(const Duration(milliseconds: 160)),
              child: child,
            ),
          );
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: Press(
            onTap: onTap,
            label:
                '${context.campus.people.byId(visit.personId).first} says: ${visit.reason}. Write the note',
            child: CustomPaint(
              painter: _BubblePainter(paper),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.1,
                  child: Text(
                    visit.reason,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.lead.weight(640).tint(Hues.slipInk),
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

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).shift(const Offset(0, 3)),
          const Radius.circular(17),
        ),
        Paint()..color = const Color(0x24102A20),
      )
      ..drawPath(
        Path()
          ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(17)))
          ..addPolygon([
            Offset(6, size.height - 20),
            Offset(26, size.height - 3),
            Offset(-9, size.height + 7),
          ], true),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
