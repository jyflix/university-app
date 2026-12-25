import '../../../core/core.dart';
import '../../shared/requests/visitors/guests.dart';
import '../../shared/requests/visitors/visitor_form.dart';
import '../kite/kite_scene.dart';
import '../kite/ward_day.dart';
import '../records/doctor_page.dart';
import 'day_line.dart';
import 'kite_chart.dart';
import 'people_to_ask.dart';
import 'tug.dart';

/// The guardian's first tab: how the student's day is going, without calling.
class IraPage extends StatefulWidget {
  const IraPage({super.key});

  @override
  State<IraPage> createState() => _IraPageState();
}

class _IraPageState extends State<IraPage> {
  final _string = KiteString();

  /// More sky than most pages give their picture, for the tail to fly in.
  static const _height = 470.0, _share = .575, _sky = 196.0;

  void _tug() {
    final campus = context.campus;
    final day = WardDay.read(campus, context.ward, campus.clock.now);
    final tug = Tug.read(context, day);
    if (!tug.ready) return say(context, '${day.ward.first} had one ${Fmt.ago(tug.last!, campus.clock.now)}. Let the string rest.', icon: Icons.air_rounded);
    final me = context.me;
    _string.send(() => tug.send(campus, me, day.ward));
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final day = WardDay.watch(context);
    final tug = Tug.watch(context, day);
    final hour = now.hour + now.minute / 60;
    final sky = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final title = SceneTitle(day.line, above: '${Fmt.greeting(hour)}, ${context.me.first}', below: day.below, ink: sky.ink, size: MediaQuery.sizeOf(context).height < 740 ? 28 : 34);
    return SceneHome(
      title: day.ward.first,
      height: _height,
      share: _share,
      picture: _sky,
      ink: sky.barInk,
      edge: SceneEdge.flat,
      scene: KiteScene(height: SceneHome.heightOf(context, height: _height, share: _share, picture: _sky, headline: title), day: day, hour: hour, string: _string, headline: title, hint: tug.ready, onTug: _tug),
      headline: title,
      children: [
        const _Ride(),
        const _ToSign(),
        const _Visit(),
        _TugLine(day: day, tug: tug, onTug: _tug),
        SectionHead('${day.ward.first}’s day', top: 22),
        DayLine(day.marks),
        const _Standing(),
        const _Exams(),
        const _Results(),
        const _Health(),
        const SectionHead('Write to'),
        const PeopleToAsk(),
        const SizedBox(height: 18),
        Builder(builder: (button) => CampusButton('Visit ${day.ward.first}', tone: Tone.quiet, icon: Icons.directions_car_filled_rounded, onTap: () => button.pushPaper(const VisitorForm(), paper: Paper.lilac))),
      ],
    );
  }
}

/// The bus the student sits in. It can be followed from here.
class _Ride extends StatelessWidget {
  const _Ride();

  @override
  Widget build(BuildContext context) {
    final trip = context.watch<TransitStore>().rideOf(context.ward.id);
    if (trip == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('On the way', top: 22),
      Press(onTap: () => context.openLink(AppLink(LinkKind.trip, trip.routeId)), give: .98, child: RideSlip(trip)),
    ]);
  }
}

/// The passes that are moving now, those that need a signature first.
class _ToSign extends StatelessWidget {
  const _ToSign();

  @override
  Widget build(BuildContext context) {
    final open = context.watch<OutpassStore>().openOf(context.ward.id);
    final sign = [for (final p in open) if (p.status == PassStatus.requested) p], rest = [for (final p in open) if (p.status != PassStatus.requested) p];
    void read(Outpass p) => context.openLink(AppLink(LinkKind.outpass, p.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (part, passes) in [if (sign.isNotEmpty) ('Needs your signature', sign), if (rest.isNotEmpty) ('Outpass', rest)]) ...[
        SectionHead(part, top: 22, action: passes == sign || sign.isEmpty ? 'All passes' : null, onAction: () => context.openLink(const AppLink(LinkKind.outpass))),
        for (final (i, p) in passes.indexed) ...[
          if (i > 0) const SizedBox(height: 14),
          Press(onTap: () => read(p), give: .98, child: SlipHero(id: '${LinkKind.outpass}-${p.id}', child: OutpassSlip(p, compact: true))),
          if (i == 0 && passes == sign) ...[const SizedBox(height: 12), CampusButton('Read and sign', icon: Icons.draw_rounded, onTap: () => read(p))],
        ],
      ],
    ]);
  }
}

/// The pass for a visit that is booked, with the code to show at the gate.
class _Visit extends StatelessWidget {
  const _Visit();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final v = context.watch<GateStore>().visitors.where((v) => v.isOf(me) && (v.status == VisitorStatus.expected || v.status == VisitorStatus.inside)).firstOrNull;
    if (v == null) return const SizedBox.shrink();
    final link = AppLink(LinkKind.visitor, v.id);
    final inside = v.status == VisitorStatus.inside;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Your visit', top: 22),
      Press(
        onTap: () => context.openLink(link),
        give: .98,
        child: SlipHero(
          id: '${LinkKind.visitor}-${v.id}',
          child: SlipNote(
            paper: Paper.lilac,
            icon: Icons.directions_car_filled_rounded,
            title: inside ? 'You are on campus' : Fmt.dayTime(v.expectedAt, now),
            line: inside ? 'Since ${Fmt.time(v.inAt!)}' : 'Show ${v.code} at ${University.mainGate}',
          ),
        ),
      ),
    ]);
  }
}

/// The button that does what pulling the kite does.
class _TugLine extends StatelessWidget {
  const _TugLine({required this.day, required this.tug, required this.onTug});
  final WardDay day;
  final Tug tug;
  final VoidCallback onTug;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final name = day.ward.first;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(children: [
        Expanded(
          child: Swap(
            child: Text(
              key: ValueKey(tug.ready),
              !tug.ready
                  ? '“${tug.text.replaceAll('.', '')}” reached $name at ${Fmt.time(tug.last!)}.'
                  : tug.night
                      ? 'The kite is down. The lamp on the hill is $name’s.'
                      : 'Pull the kite and let go. $name feels it, no need to answer.',
              style: T.body.tint(h.inkSoft),
            ),
          ),
        ),
        const SizedBox(width: 14),
        CampusButton(tug.night ? 'Say good night' : 'Tug the string', small: true, wide: false, tone: Tone.quiet, onTap: tug.ready ? onTug : null),
      ]),
    );
  }
}

/// Attendance against the exam line.
class _Standing extends StatelessWidget {
  const _Standing();

  @override
  Widget build(BuildContext context) {
    final ward = context.ward;
    final store = context.watch<AttendanceStore>();
    if (store.tallies(ward.id).isEmpty) return const SizedBox.shrink();
    final low = store.tallies(ward.id).values.where((t) => t.rate < University.attendanceBar).length;
    final bar = Fmt.percent(University.attendanceBar);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead('Attendance', action: 'All of it', onAction: () => context.openLink(const AppLink(LinkKind.register))),
      Text(
        '${Fmt.percent(store.overall(ward.id))} in all. An exam asks for $bar${low == 0 ? ', and every course has it' : ''}.',
        style: T.body.tint(context.hues.inkSoft),
      ),
      const SizedBox(height: 8),
      KiteChart(ward.id),
    ]);
  }
}

/// The next exams, soonest first.
class _Exams extends StatefulWidget {
  const _Exams();

  @override
  State<_Exams> createState() => _ExamsState();
}

class _ExamsState extends State<_Exams> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final exams = [for (final e in context.watch<ExamStore>().exams) if (e.start.isAfter(now)) e];
    if (exams.isEmpty) return const SizedBox.shrink();
    Widget row(Exam e, bool rule) => _ExamRow(e, now, rule: rule);
    return Column(children: [
      SectionHead('Exams', action: exams.length < 3 ? null : (_all ? 'Fewer' : 'All ${exams.length}'), onAction: () => setState(() => _all = !_all)),
      for (final (i, e) in exams.take(2).indexed) row(e, _all || i == 0),
      if (exams.length > 2) Fold(open: _all, child: Column(children: [for (final e in exams.skip(2)) row(e, e != exams.last)])),
    ]);
  }
}

class _ExamRow extends StatelessWidget {
  const _ExamRow(this.e, this.now, {required this.rule});
  final Exam e;
  final DateTime now;
  final bool rule;

  @override
  Widget build(BuildContext context) => CampusRow(
        leading: SizedBox(
          width: 46,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${e.start.day}', style: T.figure.size(25)),
            Text(Fmt.month(e.start), style: T.tiny.tint(context.hues.inkSoft)),
          ]),
        ),
        title: context.campus.timetable.course(e.code).name,
        sub: '${Fmt.weekdayShort(e.start)} ${Fmt.time(e.start)}, ${context.watch<AttendanceStore>().maySit(context.ward.id, e.code) ? '${e.hall.replaceAll(' ', '\u00A0')}, seat\u00A0${e.seat}' : 'not on the hall ticket yet'}',
        trailing: Text(Fmt.until(e.start, now), style: T.small.tint(context.hues.inkSoft)),
        rule: rule,
      );
}

/// The latest results, once the student has opened them.
class _Results extends StatelessWidget {
  const _Results();

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final last = ExamStore.terms.where((t) => exams.opened(t.id)).lastOrNull;
    final sealed = ExamStore.terms.where((t) => !exams.opened(t.id)).lastOrNull;
    final ward = context.ward, name = ward.first;
    final work = context.watch<WorkStore>();
    final marked = work.forSection(ward.section!).where((a) => work.stateOf(a, ward.id) == WorkState.marked).lastOrNull;
    return Column(children: [
      SectionHead('Results', action: 'All of them', onAction: () => context.openLink(const AppLink(LinkKind.result))),
      if (sealed != null)
        CampusRow(
          leading: const _Envelope(),
          title: '${sealed.name} is out',
          sub: '$name opens it first. Then you can.',
          rule: last != null,
          onTap: () => context.openLink(AppLink(LinkKind.result, sealed.id)),
        ),
      if (last != null)
        CampusRow(
          leading: SizedBox(width: 46, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(last.sgpa.toStringAsFixed(2), style: T.figure.size(25)))),
          title: last.name,
          sub: 'Out of 10, over ${Fmt.plural(last.grades.length, 'course')}',
          rule: marked != null,
          onTap: () => context.openLink(AppLink(LinkKind.result, last.id)),
        ),
      if (marked != null)
        CampusRow(
          leading: SizedBox(width: 46, child: Text('${work.submission(marked.id, ward.id)!.score}', style: T.figure.size(25))),
          title: marked.title,
          sub: 'Out of ${marked.points}, ${context.campus.timetable.course(marked.code).name}',
          rule: false,
          onTap: () => context.openLink(AppLink(LinkKind.work, marked.id)),
        ),
    ]);
  }
}

/// A result nobody has opened.
class _Envelope extends StatelessWidget {
  const _Envelope();

  @override
  Widget build(BuildContext context) => SizedBox(width: 46, child: Align(alignment: Alignment.centerLeft, child: Icon(Icons.mail_rounded, size: 27, color: context.hues.bloomText)));
}

/// One line from the health centre.
class _Health extends StatelessWidget {
  const _Health();

  @override
  Widget build(BuildContext context) {
    final h = context.hues, ward = context.ward;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Health'),
      CampusRow(
        leading: SizedBox(width: 46, child: Center(child: Text(ward.blood ?? '', style: T.figure.size(26).tint(h.ink)))),
        title: healthLine(context.watch<HealthStore>(), ward, context.watchNow()),
        sub: ward.allergies.isEmpty ? 'No allergies on file' : 'Allergic to ${Fmt.list([for (final a in ward.allergies) a.toLowerCase()])}',
        trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
        onTap: () => context.openLink(const AppLink(LinkKind.visit)),
        rule: false,
      ),
    ]);
  }
}
