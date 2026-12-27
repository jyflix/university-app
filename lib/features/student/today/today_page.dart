import '../../../core/core.dart';
import '../../shared/me/help/alert_strip.dart';
import '../../shared/week/day_thread.dart';
import '../living/mess/mess_time.dart';
import '../study/work/work_list.dart' show WorkRow;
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
  late final _trip = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
    ..addListener(_travel);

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
    final h =
        (_looking.value! +
                dx / MediaQuery.sizeOf(context).width * DayScene.perWidth(_looking.value!))
            .clamp(_first, _last);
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
  /// opens what it speaks of.
  void _tap(
    Offset at,
    List<ClassSession> classes, {
    required double clear,
    required AppLink? open,
  }) {
    if (at.dy < clear) {
      if (open != null) context.openLink(open);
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
    final next = by > 0
        ? classes.where((c) => _of(c.start) > h + .02).firstOrNull
        : classes.where((c) => _of(c.start) < h - .02).lastOrNull;
    _looking.value = next == null ? null : _of(next.start);
    setState(() {});
  }

  static double _of(DateTime d) => d.hour + d.minute / 60;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final classes = context.watch<TimetableStore>().sectionDay(me.section!, now);
    final pass = context.watch<OutpassStore>().activeOf(me.id);
    final note = context.watch<HealthStore>().restNote(me.id, now);
    final dim = context.hues.dark ? .22 : 0.0;
    return ValueListenableBuilder<double?>(
      valueListenable: _looking,
      builder: (context, looking, _) {
        final hour = looking ?? _of(now), spoken = _spoken;
        final at = spoken == null ? now : dayPlus(now, 0, (spoken * 60).round());
        final usual = pass?.outAt != null
            ? _away(context, pass!, now)
            : (note != null
                  ? _resting(context, note, now)
                  : _say(context, classes, now, now, true));
        final say = spoken == null ? usual : _say(context, classes, at, now, false);
        final sky = SkyTone.at(hour, dim: dim), ink = sky.ink;
        final headline = SceneHeadline(
          // The picture keeps its height while the sun is moved.
          like: SceneTitle(usual.line, above: usual.above, below: usual.below, ink: ink),
          child: SceneTitle(
            say.line,
            above: say.above,
            below: say.below,
            ink: ink,
            oneLine: spoken != null,
          ),
        );
        final clear = SceneTitle.clearOf(context, headline);
        return SceneHome(
          title: 'Today',
          height: _height,
          picture: _picture,
          ink: sky.barInk,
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
              onTapUp: (d) => _tap(d.localPosition, classes, clear: clear, open: say.open),
              onHorizontalDragStart: (_) => _grab(),
              onHorizontalDragUpdate: (d) => _drag(d.delta.dx, classes),
              onHorizontalDragEnd: (_) => _release(),
              onHorizontalDragCancel: _release,
              child: DayScene(
                hour: hour,
                classes: classes,
                held: _held,
                hint: !_learned,
                room:
                    SceneHome.heightOf(
                      context,
                      height: _height,
                      picture: _picture,
                      headline: headline,
                    ) -
                    clear,
              ),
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
    const AlertStrip(),
    const Desk(),
    const SectionHead('Ask for something'),
    const DeskPads(),
    const _Classes(),
    const _Due(),
    const _Tonight(),
  ];
}

/// The headline, and what it speaks of.
typedef _Say = ({String above, String line, String below, AppLink? open});

/// What to say while the student is out on [pass].
_Say _away(BuildContext context, Outpass pass, DateTime now) => (
  above: '${Fmt.greeting(now.hour + now.minute / 60)}, ${context.me.first}',
  line: pass.lateAt(now)
      ? 'You are ${Fmt.span(now.difference(pass.backBy))} late'
      : 'Out in ${pass.destination.split(',').first}',
  below: pass.lateAt(now)
      ? 'Due back ${Fmt.at(pass.backBy, now)}'
      : 'Be back ${Fmt.by(pass.backBy, now)}',
  open: AppLink(LinkKind.outpass, pass.id),
);

/// What to say to somebody the doctor sent to bed.
_Say _resting(BuildContext context, Visit note, DateTime now) => (
  above: '${Fmt.greeting(now.hour + now.minute / 60)}, ${context.me.first}',
  line: 'Rest until ${Fmt.dayIn(note.restUntil, now)}',
  below: 'You are excused from class',
  open: AppLink(LinkKind.visit, note.id),
);

/// What to say about the day at [at].
_Say _say(BuildContext context, List<ClassSession> classes, DateTime at, DateTime now, bool live) {
  final above = live
      ? '${Fmt.greeting(at.hour + at.minute / 60)}, ${context.me.first}'
      : 'At ${Fmt.time(at)}';
  final on = classes.where((c) => !c.cancelled).toList();
  final current = on.where((c) => c.phase(at) == SessionPhase.live).firstOrNull;
  if (current != null) {
    return (
      above: above,
      line: current.course.name,
      below: '${current.room}, until ${Fmt.time(current.end)}',
      open: AppLink(LinkKind.register, current.id),
    );
  }
  final next = on.where((c) => c.start.isAfter(at)).firstOrNull;
  if (next != null) {
    final wait = Fmt.minutesTo(next.start, at);
    if (live && wait <= 45) {
      return (
        above: above,
        line: '${next.course.name} in ${wait <= 1 ? 'a moment' : '$wait\u00A0min'}',
        below:
            '${next.room}${next.moved ? ', not ${next.slot.room}' : ''}, at ${Fmt.time(next.start)}',
        open: AppLink(LinkKind.register, next.id),
      );
    }
    final early = next == on.first;
    return (
      above: above,
      line: early
          ? 'First class at ${Fmt.timeShort(next.start)}'
          : 'Free until ${Fmt.timeShort(next.start)}',
      below: '${next.course.name}, ${next.room}',
      open: AppLink(LinkKind.register, next.id),
    );
  }
  if (on.isNotEmpty) {
    final (:meal, :day, :today, now: served) = nextMeal(at);
    final when = served ? 'until ${meal.closes}' : (today ? 'at ${meal.opens}' : 'tomorrow');
    return (
      above: above,
      line: 'Classes are over',
      below: '${meal.label} $when: ${listFood(meal.on(day).take(2).toList(), inside: true)}',
      open: null,
    );
  }
  final then = context.campus.timetable.nowOrNext(context.me.section!, at);
  return (
    above: above,
    line: 'No classes today',
    below: then == null
        ? 'Enjoy it'
        : '${then.course.name} ${Fmt.onDay(then.start, now)}, ${Fmt.time(then.start)}',
    open: then == null ? null : AppLink(LinkKind.register, then.id),
  );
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
    final over =
        today.isEmpty ||
        today.every(
          (c) => c.phase(now) == SessionPhase.after || c.phase(now) == SessionPhase.cancelled,
        );
    final day = over ? table.nextTeachingDay(me.section!, dayPlus(now, 1)) : dateOnly(now);
    final list = over ? table.sectionDay(me.section!, day) : today;
    return GlideColumn(
      children: [
        SectionHead(
          over ? '${Fmt.day(day, now)}’s classes' : 'Classes',
          action: 'Week',
          onAction: () => context.openLink(const AppLink(LinkKind.register)),
        ),
        for (final (i, c) in list.indexed)
          Appear(
            key: ValueKey(c.id),
            index: i,
            child: _ClassRow(c, now, mark: marks.markOf(me.id, c), last: i == list.length - 1),
          ),
      ],
    );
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
    final who = context.campus.people.byId(c.teacherId);
    return Press(
      onTap: () => context.openLink(AppLink(LinkKind.register, c.id)),
      give: .985,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 50,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  Fmt.timeShort(c.start),
                  style: T.figureSmall.size(17).tint(over ? h.inkFaint : h.ink),
                ),
              ),
            ),
            DayThread(c, now, last: last),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.course.name, style: T.lead.tint(over ? h.inkSoft : h.ink)),
                          const SizedBox(height: 2),
                          Text(
                            live
                                ? '${c.room}. ${(c.end.difference(now).inSeconds / 60).ceil()} min left'
                                : '${c.room}, ${c.moved ? 'not ${c.slot.room}' : who.styled}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.small.tint(h.inkSoft),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (c.cancelled)
                      const Pill('Cancelled')
                    else if (mark != null)
                      switch (mark!) {
                        Mark.present => const Pill(
                          'Present',
                          tone: PillTone.good,
                          icon: Icons.check_rounded,
                        ),
                        Mark.late => const Pill('Late', tone: PillTone.warn),
                        Mark.absent => const Pill('Absent', tone: PillTone.bad),
                        Mark.excused => const Pill('Excused'),
                      }
                    else if (live)
                      const Pill('Now', tone: PillTone.bloom)
                    else if (c.moved)
                      const Pill('Moved', tone: PillTone.warn)
                    else if (c.substituted)
                      const Pill('Stand-in', tone: PillTone.warn)
                    else if (c.slot.kind == SlotKind.lab)
                      const Pill('Lab'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Work that is due today or tomorrow, or was. The rest waits under Study.
class _Due extends StatelessWidget {
  const _Due();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final work = context.watch<WorkStore>();
    final due = [
      for (final a in work.toHandIn(me))
        if (daysBetween(now, a.due) <= 1) a,
    ];
    if (due.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        SectionHead(
          'To hand in',
          action: 'All work',
          onAction: () => context.openLink(const AppLink(LinkKind.work)),
        ),
        for (final (i, a) in due.indexed)
          Appear(
            key: ValueKey(a.id),
            index: i,
            child: WorkRow(a, rule: i < due.length - 1),
          ),
      ],
    );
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
    final (:meal, :day, :today, now: _) = nextMeal(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(today ? '${meal.label} at the mess' : 'Breakfast tomorrow'),
        EvenText(listFood(meal.on(day)), style: T.lead.size(18).weight(560)),
        const SizedBox(height: 4),
        Text(
          'Served ${meal.hours}.${today ? ' ${canteen.headcount(meal)} are coming.' : ''}',
          style: T.small.tint(context.hues.inkSoft),
        ),
        if (today) ...[
          const SizedBox(height: 14),
          ChoiceBar<bool?>(
            options: const {true: 'I’ll eat', false: 'Skip it'},
            value: canteen.coming(meal, me.id),
            onChanged: (v) => canteen.rsvp(meal, me.id, yes: v!),
          ),
        ],
      ],
    );
  }
}
