import '../../../core/core.dart';
import '../classes/classes_page.dart';
import 'part_page.dart';
import 'parts.dart';

/// The state of the campus in sentences, the way somebody would tell it over
/// tea. Every line opens what it talks about.
class MorningBrief extends StatelessWidget {
  const MorningBrief({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final parts = readParts(context);
    final c = context.campus;
    final finance = context.watch<FinanceStore>();
    final health = context.watch<HealthStore>();
    final passes = context.watch<OutpassStore>();
    final old = oldJobs(c);
    final low = health.runningLow;
    final late = passes.late;
    final overdue = finance.overdue.length;
    final came = parts[Part.classes]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          '**${came.figure}** ${cameToday(c) == null ? 'of students come to class this semester.' : 'came to class today.'} ${came.below}',
          onTap: () => context.push(const ClassesPage()),
        ),
        _leave(context, now),
        _Line(
          '**${Fmt.rupeesShort(finance.collected)}** of ${Fmt.rupeesShort(finance.billed)} in fees are in. ${overdue == 0 ? 'No bill is late.' : '**$overdue** ${overdue == 1 ? 'bill is' : 'bills are'} past the day.'}',
          onTap: () => context.push(const PartPage(Part.fees)),
        ),
        _Line(
          old.isEmpty
              ? 'No repair is older than a day.'
              : '**${old.length}** ${old.length == 1 ? 'repair has' : 'repairs have'} waited more than a day${old.length == 1 ? ': ' : '. The oldest is '}“${old.first.title}” in ${old.first.place}.',
          onTap: () => context.push(const PartPage(Part.repairs)),
        ),
        if (low.isNotEmpty)
          _Line(
            '${low.length == 1 ? '**${_plain(low.first)}** runs' : '**${low.take(2).map(_plain).join(' and ')}** run'} low at ${University.clinic}${low.length > 2 ? ', and ${low.length - 2} more' : ''}.',
            onTap: () => showShelf(context),
          ),
        _Line(
          late.isEmpty
              ? 'Everyone is back in time from a pass.'
              : '**${late.length == 1 ? c.people.byId(late.first.studentId).name : Fmt.plural(late.length, 'student')}** ${late.length == 1 ? 'is' : 'are'} late back${late.length == 1 ? ' from ${late.first.destination}' : ''}.',
          onTap: () => context.push(const PartPage(Part.hostel)),
          rule: false,
        ),
      ],
    );
  }

  /// `Cetirizine` for `Cetirizine 10`: the dose does not matter here.
  static String _plain(String medicine) => medicine.split(RegExp(r',| \d')).first;

  /// Who is on leave today, or else a leave that is still to come, and how many
  /// classes are left without a teacher.
  Widget _leave(BuildContext context, DateTime now) {
    final c = context.campus, today = c.clock.today;
    final all = context.watch<LeaveStore>().all;
    context.watch<TimetableStore>();
    List<ClassSession> open(Leave l) => [
      for (var d = l.from; !d.isAfter(l.to); d = DateTime(d.year, d.month, d.day + 1))
        for (final s in c.timetable.teacherDay(l.personId, d))
          if (s.teacherId == l.personId && s.start.isAfter(now)) s,
    ];
    final away = [
      for (final l in all)
        if (l.status == LeaveStatus.approved && !l.from.isAfter(today) && !l.to.isBefore(today)) l,
    ];
    if (away.isNotEmpty) {
      final names = away.length == 1
          ? c.people.byId(away.first.personId).styled
          : '${away.length} people';
      final gaps = away.expand(open).where((s) => !s.cancelled).length;
      return _Line(
        '**$names** ${away.length == 1 ? 'is' : 'are'} on leave today. ${gaps == 0 ? 'No class is left open.' : 'That leaves **${Fmt.plural(gaps, 'class', 'classes')}** open.'}',
        onTap: () =>
            context.openLink(AppLink(LinkKind.leave, away.length == 1 ? away.first.id : null)),
      );
    }
    final next =
        [
          for (final l in all)
            if (l.status != LeaveStatus.declined && l.from.isAfter(today)) l,
        ]..sort(
          (a, b) => (open(b).length - open(a).length).sign != 0
              ? open(b).length - open(a).length
              : a.from.compareTo(b.from),
        );
    if (next.isEmpty) {
      return _Line(
        'Nobody is on leave today, and nobody asked.',
        onTap: () => context.openLink(const AppLink(LinkKind.leave)),
      );
    }
    final l = next.first, asks = l.status == LeaveStatus.pending;
    // Once it is granted, a class without a cover is off.
    final gaps = open(l).where((s) => asks || s.cancelled).length;
    final fate = asks ? 'would stand open' : (gaps == 1 ? 'is cancelled' : 'are cancelled');
    final who = c.people.byId(l.personId).styled;
    return _Line(
      'Nobody is on leave today. **$who** ${asks ? 'asks to be' : 'is'} away ${Fmt.onDay(l.from, now)}${gaps == 0 ? '.' : ', and **${Fmt.plural(gaps, 'class', 'classes')}** $fate.'}',
      onTap: () => context.openLink(AppLink(LinkKind.leave, l.id)),
    );
  }
}

/// One sentence of the brief. Whatever stands between two `**` is highlighted.
class _Line extends StatelessWidget {
  const _Line(this.text, {required this.onTap, this.rule = true});
  final String text;
  final VoidCallback onTap;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final plain = T.style(18, 460, height: 1.32).tint(h.inkSoft),
        strong = T.style(18, 720, height: 1.32).tint(h.ink);
    return Press(
      onTap: onTap,
      give: .985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final (i, t) in text.split('**').indexed)
                        TextSpan(text: t, style: i.isOdd ? strong : plain),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Icon(Icons.chevron_right_rounded, size: 22, color: h.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a sheet with the medicines the clinic is short of, and a button to
/// write to the doctor.
Future<void> showShelf(BuildContext context) {
  final page = Navigator.of(context).context;
  final health = context.campus.health;
  final doctor = context.campus.people.persona(Role.health);
  final low = [
    for (final e in health.shelf.entries)
      if (e.value < HealthStore.lowStock) e,
  ]..sort((a, b) => a.value.compareTo(b.value));
  return showCampusSheet<void>(
    context,
    title: 'Running low',
    lead:
        'The shelf at ${University.clinic} is topped up when fewer than ${HealthStore.lowStock} are left.',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in low)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Fact(e.key, e.value == 0 ? 'None left' : '${e.value} left', strong: true),
                const SizedBox(height: 4),
                MeterBar(
                  e.value / HealthStore.lowStock,
                  color: sheet.hues.bad,
                  label: '${e.key}, ${e.value} left',
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        CampusButton(
          'Write to ${doctor.styled}',
          icon: Icons.chat_bubble_rounded,
          onTap: () {
            Navigator.pop(sheet);
            page.writeTo(doctor);
          },
        ),
      ],
    ),
  );
}
