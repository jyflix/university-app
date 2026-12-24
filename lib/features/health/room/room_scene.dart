import '../../../core/core.dart';
import '../queue/waited.dart';
import 'door_painter.dart';
import 'front_painter.dart';
import 'room_motion.dart';
import 'room_plan.dart';
import 'veranda_painter.dart';

/// Room 1 from the doctor's chair. Slide the door open and the next person on
/// the bench gets up, walks in and sits down across the desk.
class RoomScene extends StatefulWidget {
  const RoomScene({super.key, required this.clear, required this.onNote, required this.onShelf});

  /// Where the headline ends.
  final double clear;

  /// The pad on the desk, or the person across it.
  final VoidCallback onNote;

  /// The jar on the desk.
  final VoidCallback onShelf;

  @override
  State<RoomScene> createState() => _RoomSceneState();
}

class _RoomSceneState extends State<RoomScene> with SingleTickerProviderStateMixin {
  late final _motion = RoomMotion(this, onShut: () => mounted ? Buzz.thud(context) : null);
  Pulse? _pulse;
  RoomPlan? _plan;

  /// Where everybody on the bench sat last, by visit.
  final _places = <String, double>{};
  String? _inside;
  double _woken = -100;

  /// Hidden once the door was moved.
  bool _hint = true;

  @override
  void initState() {
    super.initState();
    final campus = context.campus;
    if (campus.health.inRoom case final v?) {
      _inside = v.id;
      _motion.seat(campus.people.byId(v.personId).face);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final health = context.watch<HealthStore>();
    _pulse ??= Pulse(Ambient.of(context));
    _pulse!.pace = (52 + 14 * health.queue.length.clamp(0, 7)) / 60;
    final now = health.inRoom;
    if (now?.id == _inside) return;
    final was = _inside;
    _inside = now?.id;
    // Read now: the next build forgets who has got up.
    final from = Offset(_places[now?.id] ?? .5, 0), calm = context.calm;
    afterFrame(this, () {
      if (now != null) {
        _motion.enter(context.campus.people.byId(now.personId).face, from, calm: calm);
      } else if (was != null) {
        _motion.leave(const Offset(.16, 0), calm: calm);
      }
    });
  }

  @override
  void dispose() {
    _motion.dispose();
    _pulse?.dispose();
    super.dispose();
  }

  void _pull(DragUpdateDetails d) {
    final plan = _plan!, health = context.campus.health;
    final out = d.localPosition.dx < plan.opening.center.dx ? -d.delta.dx : d.delta.dx;
    final taken = _inside != null;
    final before = _motion.open;
    _motion.pull(out / plan.leaf, taken: taken);
    if (_hint) setState(() => _hint = false);
    if (!taken && before < RoomMotion.enough && _motion.open >= RoomMotion.enough) {
      Buzz.thud(context);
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
    final people = context.campus.people;
    final now = context.watchNow(), hour = now.hour + now.minute / 60;
    final light = IndoorLight.of(context), tone = SkyTone.at(hour, dim: light.night ? .22 : 0);
    // The lamp on the veranda keeps faces readable at night.
    final lit = tone.night > 0 ? SkyTone.lerp(tone, SkyTone.at(17), .5 * tone.night) : tone;
    final time = Ambient.of(context);
    final queue = health.queue, inside = health.inRoom;
    // Whoever has waited longest behind the first one has nodded off.
    final sleeper = [for (final v in queue.skip(1).take(RoomPlan.seats - 1)) if (waited(v, now) >= 10) v].firstOrNull;
    return LayoutBuilder(builder: (context, box) {
      final plan = _plan = RoomPlan(box.biggest, clear: widget.clear);
      _places
        ..clear()
        ..addAll({for (final (i, v) in queue.indexed) v.id: plan.slot(i.clamp(0, RoomPlan.seats - 1)).dx / box.maxWidth});
      Widget layer(CustomPainter painter) => Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: painter))));
      Widget touch(Rect at, String label, VoidCallback onTap) {
        final reach = Rect.fromCenter(center: at.center, width: at.width < 46 ? 46 : at.width, height: at.height < 46 ? 46 : at.height);
        return Positioned.fromRect(rect: reach, child: Press(onTap: onTap, label: label, give: 1, child: const SizedBox.expand()));
      }

      return Stack(children: [
        layer(VerandaPainter(plan, tone, hour, time)),
        Positioned.fill(
          child: ClipRect(
            clipper: _Doorway(plan.opening),
            child: Stack(clipBehavior: Clip.none, children: [
              for (final (i, v) in queue.take(RoomPlan.seats).indexed)
                SceneFigure(
                  people.byId(v.personId).face,
                  key: ValueKey(v.id),
                  at: plan.slot(i),
                  height: plan.person,
                  seed: v.token * 7,
                  sitting: true,
                  asleep: v == sleeper,
                  tone: lit,
                  tag: _Token(v.token, first: i == 0),
                  label: '${people.byId(v.personId).name}, token ${v.token}, ${waitedLine(v, now)}',
                  onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
                ),
            ]),
          ),
        ),
        layer(PorchPainter(plan, lit, time, woken: _woken, sleeper: sleeper == null ? null : queue.indexOf(sleeper))),
        layer(DoorPainter(plan, light, tone, _motion, taken: inside != null)),
        layer(PulsePainter(plan, light, _pulse!)),
        Positioned.fromRect(
          rect: plan.opening,
          child: Semantics(
            label: inside == null ? (queue.isEmpty ? 'The door, ajar. Nobody is waiting.' : 'The door, ajar') : 'The door, shut',
            onTapHint: 'Call the next person in',
            onTap: inside == null && queue.isNotEmpty ? health.callNext : null,
            child: _DoorDrag(
              onDown: _motion.grab,
              onMove: (d) => _pull(DragUpdateDetails(globalPosition: d.globalPosition, delta: d.delta, localPosition: d.localPosition + plan.opening.topLeft)),
              onEnd: _drop,
            ),
          ),
        ),
        touch(Rect.fromCenter(center: plan.cat + const Offset(0, -14), width: 48, height: 40), 'The cat', _stroke),
        layer(ChairPainter(plan, light, _motion, time)),
        if (_hint && inside == null && queue.isNotEmpty && !context.calm) _Arrows(plan),
        if (inside != null) _Says(plan, _motion, inside, light, onTap: widget.onNote),
        layer(DeskPainter(plan, light, jar: (health.shelf['Lozenges'] ?? 0) / 40)),
        touch(plan.jar, 'The jar. Open the medicine shelf', widget.onShelf),
        if (inside != null) touch(plan.pad, 'The note pad. Write the note', widget.onNote),
        if (queue.length > RoomPlan.seats)
          Positioned(
            right: plan.size.width - plan.opening.right + 8,
            top: plan.opening.top + 8,
            child: IgnorePointer(child: Pill('${queue.length - RoomPlan.seats} more standing')),
          ),
      ]);
    });
  }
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

class _Doorway extends CustomClipper<Rect> {
  const _Doorway(this.at);
  final Rect at;

  @override
  Rect getClip(Size size) => at;

  @override
  bool shouldReclip(_Doorway old) => old.at != at;
}

/// The paper token somebody holds.
class _Token extends StatelessWidget {
  const _Token(this.number, {required this.first});
  final int number;
  final bool first;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: Container(
          padding: const EdgeInsets.fromLTRB(7, 1, 7, 2),
          decoration: BoxDecoration(color: first ? const Color(0xFFFFF4E2) : Paper.mint.day, borderRadius: BorderRadius.circular(5)),
          child: Text('$number', style: T.figureSmall.size(first ? 16 : 13.5).weight(760).tint(Hues.slipInk)),
        ),
      );
}

/// Two arrows on the handles that say: pull these apart.
class _Arrows extends StatelessWidget {
  const _Arrows(this.plan);
  final RoomPlan plan;

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context), o = plan.opening;
    return Positioned(
      left: o.left,
      right: plan.size.width - o.right,
      top: o.top + o.height * .5 - 13,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: time,
            builder: (context, _) {
              final wave = (time.value * .7) % 1.7;
              final go = Curves.easeOut.transform(wave.clamp(0, 1));
              return Opacity(
                opacity: wave < 1 ? 1 - .7 * go : .3 + .7 * (wave - 1) / .7,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final right in const [false, true]) ...[
                    if (right) SizedBox(width: plan.leaf * RoomMotion.rest * 2 + 26),
                    Transform.translate(offset: Offset((right ? 7 : -7) * go, 0), child: Icon(right ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 26, color: const Color(0xFFFFF4E2))),
                  ],
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// What the person across the desk came with, in their words.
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
          final t = motion.sit >= 1 ? 1.0 : 0.0;
          return AnimatedScale(scale: t == 1 ? 1 : .6, alignment: Alignment.bottomLeft, duration: context.motion(Moves.brisk), curve: Moves.spring, child: AnimatedOpacity(opacity: t, duration: context.motion(const Duration(milliseconds: 160)), child: child));
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: Press(
            onTap: onTap,
            label: '${context.campus.people.byId(visit.personId).first} says: ${visit.reason}. Write the note',
            child: CustomPaint(
              painter: _BubblePainter(paper),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
                child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Text(visit.reason, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.lead.weight(640).tint(Hues.slipInk))),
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
      ..drawRRect(RRect.fromRectAndRadius((Offset.zero & size).shift(const Offset(0, 3)), const Radius.circular(17)), Paint()..color = const Color(0x24102A20))
      ..drawPath(
        Path()
          ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(17)))
          ..addPolygon([Offset(6, size.height - 20), Offset(26, size.height - 3), Offset(-9, size.height + 7)], true),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
