import '../../../core/core.dart';
import 'rooms.dart';

/// All rooms against the hours of one day. Every class is a slip pinned where
/// it takes place. Pull one up or down to move it to another room.
class RoomChart extends StatefulWidget {
  const RoomChart({
    super.key,
    required this.classes,
    required this.isOn,
    required this.onTap,
    required this.onMove,
  });
  final List<ClassSession> classes;

  /// Whether a class is one of those looked for. The others are drawn paler.
  final bool Function(ClassSession) isOn;
  final ValueChanged<ClassSession> onTap;
  final void Function(ClassSession s, String room) onMove;

  static const row = 46.0;
  static const _from = 9.0, _to = 16.0;

  @override
  State<RoomChart> createState() => _RoomChartState();
}

class _RoomChartState extends State<RoomChart> {
  ClassSession? _held;
  double _pull = 0;

  int _rowOf(ClassSession s) => rooms.indexOf(s.room);
  int get _target => (_rowOf(_held!) + (_pull / RoomChart.row).round()).clamp(0, rooms.length - 1);

  void _move(ClassSession s, DragUpdateDetails d) {
    final before = _target;
    setState(() => _pull += d.delta.dy);
    if (_target != before) Buzz.tick(context);
  }

  void _drop(ClassSession s) {
    final table = context.campus.timetable;
    final moved = _pull.abs() > 6, room = rooms[_target];
    setState(() {
      _held = null;
      _pull = 0;
    });
    if (!moved) return widget.onTap(s);
    if (room == s.room) return;
    if (takenBy(table, room, s) case final other?) {
      Buzz.thud(context);
      say(
        context,
        '$room has ${other.slot.section} at that hour',
        icon: Icons.block_rounded,
        paper: Paper.buff,
      );
      return;
    }
    Buzz.thud(context);
    widget.onMove(s, room);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final table = context.watch<TimetableStore>();
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    final side = 74 * scale.scale(1);
    const row = RoomChart.row, head = 24.0;
    final tall = head + rooms.length * row;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth - side;
        double x(double hour) =>
            side + (hour - RoomChart._from) / (RoomChart._to - RoomChart._from) * wide;
        double hourOf(DateTime d) => d.hour + d.minute / 60;
        final today = widget.classes.isNotEmpty && sameDay(widget.classes.first.date, now);
        final held = _held;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scale),
          child: SizedBox(
            height: tall,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GridPainter(
                      side: side,
                      head: head,
                      line: h.line,
                      well: h.well,
                      hours: (RoomChart._to - RoomChart._from).round(),
                    ),
                  ),
                ),
                for (var hour = RoomChart._from.round(); hour < RoomChart._to; hour++)
                  Positioned(
                    left: x(hour.toDouble()) + 3,
                    top: 2,
                    child: Text('${hour > 12 ? hour - 12 : hour}', style: T.tiny.tint(h.inkSoft)),
                  ),
                for (final (i, r) in rooms.indexed)
                  Positioned(
                    left: 0,
                    top: head + i * row,
                    width: side - 6,
                    height: row,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        r,
                        maxLines: 1,
                        style: T.small
                            .weight(held != null && _target == i ? 720 : 520)
                            .tint(held != null && _target == i ? h.ink : h.inkSoft),
                      ),
                    ),
                  ),
                // The line of the present hour runs behind the slips, or it would
                // strike them through.
                if (today && hourOf(now) >= RoomChart._from && hourOf(now) < RoomChart._to)
                  Positioned(
                    left: x(hourOf(now)) - 1,
                    top: head - 6,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(
                        width: 2,
                        decoration: BoxDecoration(
                          color: h.bad,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  ),
                // Where the slip would land, and whether it can.
                if (held != null)
                  AnimatedPositioned(
                    duration: context.motion(Moves.quick),
                    left: x(hourOf(held.start)) - 3,
                    width: x(hourOf(held.end)) - x(hourOf(held.start)) + 6,
                    top: head + _target * row + 2,
                    height: row - 4,
                    child: Builder(
                      builder: (context) {
                        final free = takenBy(table, rooms[_target], held) == null;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            color: free ? h.goodWash : h.badWash,
                            border: Border.all(color: free ? h.good : h.bad, width: 2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: free ? null : Icon(Icons.block_rounded, color: h.bad, size: 18),
                        );
                      },
                    ),
                  ),
                for (final s in [
                  for (final s in widget.classes)
                    if (s.id != held?.id) s,
                  ?held,
                ])
                  AnimatedPositioned(
                    key: ValueKey(s.id),
                    duration: s.id == held?.id ? Duration.zero : context.motion(Moves.settle),
                    curve: Moves.spring,
                    left: x(hourOf(s.start)),
                    width: x(hourOf(s.end)) - x(hourOf(s.start)),
                    top:
                        head +
                        _rowOf(s) * row +
                        (s.id == held?.id
                            ? _pull.clamp(-_rowOf(s) * row, (rooms.length - 1 - _rowOf(s)) * row)
                            : 0),
                    height: row,
                    child: _block(context, s, now),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _block(BuildContext context, ClassSession s, DateTime now) {
    final fixed = s.cancelled || !s.start.isAfter(now) || s.substituted;
    final on = widget.isOn(s);
    final block = AnimatedOpacity(
      opacity: on ? 1 : .2,
      duration: context.motion(Moves.brisk),
      child: AnimatedScale(
        scale: s.id == _held?.id ? 1.12 : 1,
        duration: context.motion(Moves.quick),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(1, 5, 1, 5),
          child: _ClassSlip(s, over: s.end.isBefore(now), lifted: s.id == _held?.id),
        ),
      ),
    );
    return Semantics(
      button: true,
      label:
          '${s.course.name}, ${s.slot.section}, ${s.room}, ${Fmt.time(s.start)}${s.cancelled ? ', cancelled' : ''}',
      onTap: () => widget.onTap(s),
      excludeSemantics: true,
      child: fixed || !on
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onTap(s),
              child: block,
            )
          : EagerDrag(
              onStart: (_) {
                Buzz.tap(context);
                setState(() {
                  _held = s;
                  _pull = 0;
                });
              },
              onMove: (d) => _move(s, d),
              onEnd: (_) => _drop(s),
              child: block,
            ),
    );
  }
}

class _ClassSlip extends StatelessWidget {
  const _ClassSlip(this.s, {required this.over, required this.lifted});
  final ClassSession s;
  final bool over;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, tone = sectionTone(s.slot.section);
    final gone = s.cancelled;
    final fill = gone ? h.ground : (over ? Color.lerp(tone, h.ground, .55)! : tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(5),
        border: gone ? Border.all(color: h.inkFaint, width: 1.4) : null,
        boxShadow: lifted
            ? const [BoxShadow(color: Color(0x40150A1E), offset: Offset(0, 6), blurRadius: 10)]
            : null,
      ),
      child: Center(
        child: gone
            ? Icon(Icons.close_rounded, size: 18, color: h.inkSoft)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shortSection(s.slot.section),
                    maxLines: 1,
                    style: T.figureSmall.tint(over ? h.ink : Hues.on(fill)),
                  ),
                  if (s.substituted)
                    Icon(Icons.swap_horiz_rounded, size: 13, color: over ? h.ink : Hues.on(fill)),
                ],
              ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.side,
    required this.head,
    required this.line,
    required this.well,
    required this.hours,
  });
  final double side;
  final double head;
  final Color line;
  final Color well;
  final int hours;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = line;
    for (var i = 0; i <= rooms.length; i++) {
      canvas.drawRect(Rect.fromLTWH(0, head + i * RoomChart.row - .5, size.width, 1), p);
    }
    final step = (size.width - side) / hours;
    for (var i = 0; i <= hours; i++) {
      canvas.drawRect(Rect.fromLTWH(side + i * step - .5, head, 1, size.height - head), p);
    }
    // The lunch hour is shaded, because nobody teaches then.
    canvas.drawRect(
      Rect.fromLTRB(side + step * 4, head, side + step * 5, size.height),
      p..color = well.withValues(alpha: .7),
    );
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.side != side || old.line != line || old.well != well;
}
