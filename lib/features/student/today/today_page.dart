import '../../../core/core.dart';
import 'day_scene.dart';
import 'desk.dart';

/// The student's day: the sky is the timetable, the desk holds whatever is
/// moving, and below is what comes next.
class TodayPage extends StatefulWidget {
  const TodayPage({super.key});

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with SingleTickerProviderStateMixin {
  /// Carries the sun to where it was sent, and back to where it belongs.
  late final _trip = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)..addListener(_travel);

  /// The hour being looked at. Null follows the clock.
  final _looking = ValueNotifier<double?>(null);

  /// Where the trip starts, and where it stops for a while.
  double _from = 0;
  double? _stop;
  bool _held = false;
  bool _learned = false;
  int _bead = -1;

  static const _first = 5.4, _last = 23.4;

  /// The share of a trip after which the sun heads home.
  static const _leave = .75;
  static const _height = 432.0, _picture = 190.0;

  @override
  void dispose() {
    _trip.dispose();
    _looking.dispose();
    super.dispose();
  }

  double get _now => context.campus.clock.hour;

  void _travel() {
    if (_held) return;
    final t = _trip.value, stop = _stop;
    if (_trip.isCompleted) {
      _looking.value = null;
      setState(() {});
    } else if (context.calm) {
      _looking.value = t < _leave ? stop : null;
    } else if (stop == null) {
      _looking.value = _from + (_now - _from) * Moves.spring.transform(t);
    } else if (t < _leave) {
      _looking.value = _from + (stop - _from) * Moves.calm.transform((t / .22).clamp(0, 1));
    } else {
      _looking.value = stop + (_now - stop) * Moves.calm.transform((t - _leave) / (1 - _leave));
    }
  }

  /// The hour the headline speaks of. On a trip that is where the sun is going,
  /// not every class it passes. Null speaks of now.
  double? get _spoken => !_trip.isAnimating
      ? _looking.value
      : _trip.value < _leave
          ? _stop
          : null;

  void _send(double? stop) {
    _from = _looking.value ?? _now;
    _stop = stop;
    _trip
      ..duration = Duration(milliseconds: stop == null ? 900 : 3900)
      ..forward(from: 0);
  }

  void _grab() {
    _trip.stop();
    _looking.value ??= _now.clamp(_first, _last);
    _bead = -1;
    setState(() => _held = _learned = true);
  }

  void _drag(double dx, List<ClassSession> classes) {
    final h = (_looking.value! + dx / MediaQuery.sizeOf(context).width * DayScene.perWidth(_looking.value!)).clamp(_first, _last);
    _looking.value = h;
    final bead = classes.indexWhere((c) => h >= _of(c.start) && h < _of(c.end));
    if (bead != _bead) {
      _bead = bead;
      if (bead >= 0) Buzz.tick(context);
    }
  }

  void _release() {
    // Taps and scrolls that begin on the scene end here too.
    if (!_held) return;
    setState(() => _held = false);
    if (context.calm) {
      _looking.value = null;
    } else {
      _send(null);
    }
  }

  /// A tap on the path sends the sun there for a moment. A tap on the headline
  /// opens the class it speaks of.
  void _tap(Offset at, List<ClassSession> classes, {required double clear, required String? id}) {
    if (at.dy < clear) {
      if (id != null) context.openLink(AppLink(LinkKind.register, id));
      return;
    }
    final h = DayScene.hourAt(at.dx / MediaQuery.sizeOf(context).width);
    final near = classes.where((c) => h > _of(c.start) - .2 && h < _of(c.end) + .2).firstOrNull;
    Buzz.tick(context);
    setState(() => _learned = true);
    _send(near == null ? h : (_of(near.start) + _of(near.end)) / 2);
  }

  /// For screen readers: jumps from class to class.
  void _step(int by, List<ClassSession> classes) {
    _trip.stop();
    final h = _looking.value ?? _now;
    final next = by > 0 ? classes.where((c) => _of(c.start) > h + .02).firstOrNull : classes.where((c) => _of(c.start) < h - .02).lastOrNull;
    _looking.value = next == null ? null : _of(next.start);
    setState(() {});
  }

  static double _of(DateTime d) => d.hour + d.minute / 60;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final classes = context.watch<TimetableStore>().sectionDay(me.section!, now);
    final dim = context.hues.dark ? .22 : 0.0;
    return ValueListenableBuilder<double?>(
      valueListenable: _looking,
      builder: (context, looking, _) {
        final hour = looking ?? _of(now), spoken = _spoken;
        final at = spoken == null ? now : dateOnly(now).add(Duration(minutes: (spoken * 60).round()));
        final usual = _say(context, classes, now, now, true);
        final say = spoken == null ? usual : _say(context, classes, at, now, false);
        final ink = DayScene.inkAt(hour, dim);
        final headline = SceneHeadline(
          // The picture keeps its height while the sun is moved.
          like: SceneTitle(usual.line, above: usual.above, below: usual.below, ink: ink),
          child: SceneTitle(say.line, above: say.above, below: say.below, ink: ink, oneLine: spoken != null),
        );
        final clear = SceneTitle.clearOf(context, headline);
        return SceneHome(
          title: 'Today',
          height: _height,
          picture: _picture,
          ink: ink,
          scene: Semantics(
            slider: true,
            label: 'The day',
            value: '${Fmt.time(at)}. ${say.line}. ${say.below}',
            increasedValue: 'Next class',
            decreasedValue: 'Class before',
            onIncrease: () => _step(1, classes),
            onDecrease: () => _step(-1, classes),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _tap(d.localPosition, classes, clear: clear, id: say.id),
              onHorizontalDragStart: (_) => _grab(),
              onHorizontalDragUpdate: (d) => _drag(d.delta.dx, classes),
              onHorizontalDragEnd: (_) => _release(),
              onHorizontalDragCancel: _release,
              child: DayScene(hour: hour, classes: classes, held: _held, hint: !_learned, room: SceneHome.heightOf(context, height: _height, picture: _picture, headline: headline) - clear),
            ),
          ),
          headline: headline,
          children: _below,
        );
      },
    );
  }

  /// Kept as one list, so moving the sun does not rebuild the page under it.
  late final _below = <Widget>[
    const Desk(),
    const SectionHead('Ask for something'),
    const DeskPads(),
    const _Classes(),
    const _Due(),
    const _Tonight(),
  ];
}

/// The [id] is that of the class it speaks of.
typedef _Say = ({String above, String line, String below, String? id});

/// What to say about the day at [at].
_Say _say(BuildContext context, List<ClassSession> classes, DateTime at, DateTime now, bool live) {
  final above = live ? '${Fmt.greeting(at.hour + at.minute / 60)}, ${context.me.first}' : 'At ${Fmt.time(at)}';
  final on = classes.where((c) => !c.cancelled).toList();
  final current = on.where((c) => c.phase(at) == SessionPhase.live).firstOrNull;
  if (current != null) return (above: above, line: current.course.name, below: '${current.room}, until ${Fmt.time(current.end)}', id: current.id);
  final next = on.where((c) => c.start.isAfter(at)).firstOrNull;
  if (next != null) {
    final wait = next.start.difference(at).inMinutes;
    if (live && wait <= 45) return (above: above, line: '${next.course.name} in ${wait < 1 ? 'a moment' : '$wait min'}', below: '${next.room}, at ${Fmt.time(next.start)}', id: next.id);
    final early = next == on.first;
    return (above: above, line: early ? 'First class at ${Fmt.timeShort(next.start)}' : 'Free until ${Fmt.timeShort(next.start)}', below: '${next.course.name}, ${next.room}', id: next.id);
  }
  if (on.isNotEmpty) {
    final meal = Meal.around(at.hour + at.minute / 60);
    final food = CanteenStore.mess[at.weekday]?[meal] ?? const [];
    return (above: above, line: 'Classes are over', below: '${meal.label} next: ${food.take(2).join(' and ').toLowerCase()}', id: null);
  }
  final then = context.campus.timetable.nowOrNext(context.me.section!, at);
  return (above: above, line: 'No classes today', below: then == null ? 'Enjoy it' : '${then.course.name} ${Fmt.onDay(then.start, now)}, ${Fmt.time(then.start)}', id: then?.id);
}

/// Today's classes, or the next day that has any.
class _Classes extends StatelessWidget {
  const _Classes();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final table = context.watch<TimetableStore>();
    final marks = context.watch<AttendanceStore>();
    final today = table.sectionDay(me.section!, now);
    final over = today.isEmpty || today.every((c) => c.phase(now) == SessionPhase.after || c.phase(now) == SessionPhase.cancelled);
    final day = over ? table.nextTeachingDay(me.section!, dateOnly(now).add(const Duration(days: 1))) : dateOnly(now);
    final list = over ? table.sectionDay(me.section!, day) : today;
    return Column(children: [
      SectionHead(over ? '${Fmt.day(day, now)}’s classes' : 'Classes', action: 'Week', onAction: () => context.openLink(const AppLink(LinkKind.register))),
      for (final (i, c) in list.indexed) Appear(index: i, child: _ClassRow(c, now, mark: marks.markOf(me.id, c), last: i == list.length - 1)),
    ]);
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow(this.c, this.now, {required this.mark, required this.last});
  final ClassSession c;
  final DateTime now;
  final Mark? mark;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final phase = c.phase(now);
    final live = phase == SessionPhase.live;
    final over = phase == SessionPhase.after || phase == SessionPhase.cancelled;
    final tone = c.cancelled ? h.inkFaint : h.tone(c.course.tone);
    final who = context.campus.people.byId(c.teacherId);
    return Press(
      onTap: () => context.openLink(AppLink(LinkKind.register, c.id)),
      give: .985,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(Fmt.timeShort(c.start), style: T.figureSmall.size(17).tint(over ? h.inkFaint : h.ink)),
            ),
          ),
          SizedBox(width: 22, child: CustomPaint(painter: _ThreadPainter(tone, h.line, c.progress(now), live: live, over: over, last: last))),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.course.name, style: T.lead.tint(over ? h.inkSoft : h.ink)),
                    const SizedBox(height: 2),
                    Text(live ? '${c.room}. ${(c.end.difference(now).inSeconds / 60).ceil()} min left' : '${c.room}, ${who.styled}', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.tint(h.inkSoft)),
                  ]),
                ),
                const SizedBox(width: 10),
                if (c.cancelled)
                  const Pill('Cancelled')
                else if (mark != null)
                  switch (mark!) {
                    Mark.present => const Pill('Present', tone: PillTone.good, icon: Icons.check_rounded),
                    Mark.late => const Pill('Late', tone: PillTone.warn),
                    Mark.absent => const Pill('Absent', tone: PillTone.bad),
                    Mark.excused => const Pill('Excused'),
                  }
                else if (live)
                  const Pill('Now', tone: PillTone.bloom)
                else if (c.substituted)
                  const Pill('Substitute', tone: PillTone.warn)
                else if (c.slot.kind == SlotKind.lab)
                  const Pill('Lab'),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The thread that ties the day together. It fills as a class goes by.
class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.color, this.rest, this.progress, {required this.live, required this.over, required this.last});
  final Color color;
  final Color rest;
  final double progress;
  final bool live;
  final bool over;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 24.0;
    final x = size.width / 2;
    final line = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = rest;
    if (!last) canvas.drawLine(Offset(x, y), Offset(x, size.height + y), line);
    if (live || over) canvas.drawLine(Offset(x, y), Offset(x, y + (last ? 0 : size.height * (over ? 1 : progress))), line..color = color.withValues(alpha: over ? .4 : 1));
    if (live) canvas.drawCircle(Offset(x, y), 10, Paint()..color = color.withValues(alpha: .25));
    canvas.drawCircle(Offset(x, y), 6, Paint()..color = over ? Color.lerp(rest, color, .5)! : color);
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.progress != progress || old.color != color || old.live != live || old.over != over || old.last != last;
}

/// Work due within a week.
class _Due extends StatelessWidget {
  const _Due();

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final me = context.me;
    final work = context.watch<WorkStore>();
    final due = [
      for (final a in work.forSection(me.section!))
        if (work.stateOf(a, me.id) == WorkState.open && a.due.difference(now).inDays < 8) a
    ];
    if (due.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      SectionHead('To hand in', action: 'All work', onAction: () => context.openLink(const AppLink(LinkKind.work))),
      for (final (i, a) in due.indexed)
        Appear(
          index: i,
          child: CampusRow(
            leading: GlyphDisc(Icons.description_rounded, fill: h.tone(context.campus.timetable.course(a.code).tone).withValues(alpha: h.dark ? .28 : .16), ink: h.ink),
            title: a.title,
            sub: context.campus.timetable.course(a.code).name,
            trailing: Pill(Fmt.day(a.due, now), tone: a.due.difference(now).inHours < 30 ? PillTone.warn : PillTone.plain),
            onTap: () => context.openLink(AppLink(LinkKind.work, a.id)),
            rule: i < due.length - 1,
          ),
        ),
    ]);
  }
}

/// What the mess is serving next, and whether to expect you.
class _Tonight extends StatelessWidget {
  const _Tonight();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final canteen = context.watch<CanteenStore>();
    final me = context.me;
    if (me.room == null) return const SizedBox.shrink();
    final hour = now.hour + now.minute / 60;
    final meal = Meal.around(hour);
    final day = meal == Meal.breakfast && hour > Meal.dinner.to ? now.add(const Duration(days: 1)) : now;
    final food = CanteenStore.mess[day.weekday]?[meal] ?? const [];
    final coming = canteen.coming(meal, me.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead('${meal.label} at the mess'),
      Text(_listed(food), style: T.lead.size(18).weight(560)),
      const SizedBox(height: 4),
      Text('Served ${_clock(meal.from)} to ${_clock(meal.to)}. ${canteen.headcount(meal)} are coming.', style: T.small.tint(context.hues.inkSoft)),
      const SizedBox(height: 14),
      ChoiceBar<bool?>(options: const {true: 'I’ll eat', false: 'Skip it'}, value: coming, onChanged: (v) => canteen.rsvp(meal, me.id, yes: v!)),
    ]);
  }

  /// "Idli, sambar, coconut chutney and coffee". The last two words stay on
  /// one line.
  static String _listed(List<String> food) => [
        for (final (i, dish) in food.indexed)
          switch (i) {
            0 => dish,
            _ when i < food.length - 1 => ', ${dish[0].toLowerCase()}${dish.substring(1)}',
            _ => ' and ${dish[0].toLowerCase()}${dish.substring(1)}'.replaceAll(' ', '\u00A0').replaceFirst('\u00A0', ' '),
          },
      ].join();

  static String _clock(double h) => Fmt.time(DateTime(2000, 1, 1, h.floor(), ((h % 1) * 60).round()));
}
